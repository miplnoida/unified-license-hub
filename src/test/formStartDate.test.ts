import { describe, expect, it } from 'vitest';
import {
  START_DATE_PAST_MESSAGE,
  businessDateStartIso,
  businessOffsetMinutes,
  businessToday,
  isStartDateRefusal,
  isVersionEffective,
  pickServedVersion,
  previousVersionRetireIso,
  startDateError,
  startDateInputValue,
} from '@/lib/formStartDate';

// 9 Dec 2026, 02:00 UTC is still 8 Dec, 21:00 in a UTC-5 business timezone.
const earlyUtc = new Date('2026-12-09T02:00:00Z');
const midday = new Date('2026-12-09T12:00:00Z');

describe('business timezone', () => {
  it('reads the offset from the General setting', () => {
    expect(businessOffsetMinutes('utc-5')).toBe(-300);
    expect(businessOffsetMinutes('utc+0')).toBe(0);
    expect(businessOffsetMinutes('utc+5:30')).toBe(330);
  });

  it('uses the business calendar date, not the viewer or UTC date', () => {
    expect(businessToday('utc-5', earlyUtc)).toBe('2026-12-08');
    expect(businessToday('utc+0', earlyUtc)).toBe('2026-12-09');
  });

  it('stores a start date as midnight of that date in the business timezone', () => {
    expect(businessDateStartIso('2026-12-09', 'utc-5')).toBe('2026-12-09T05:00:00.000Z');
    expect(startDateInputValue('2026-12-09T05:00:00.000Z', 'utc-5')).toBe('2026-12-09');
    // dates saved before the rule were written at 00:00 UTC
    expect(startDateInputValue('2026-03-23T00:00:00+00:00', 'utc-5')).toBe('2026-03-23');
  });
});

describe('start date must be today or later', () => {
  it('rejects yesterday with the required message', () => {
    expect(startDateError('2026-12-08', 'utc-5', midday)).toBe(START_DATE_PAST_MESSAGE);
    expect(START_DATE_PAST_MESSAGE).toBe('Start date must be today or later.');
  });

  it('allows today, future dates and an empty field', () => {
    expect(startDateError('2026-12-09', 'utc-5', midday)).toBeNull();
    expect(startDateError('2027-01-15', 'utc-5', midday)).toBeNull();
    expect(startDateError('', 'utc-5', midday)).toBeNull();
  });

  it('judges today by the business date', () => {
    expect(startDateError('2026-12-08', 'utc-5', earlyUtc)).toBeNull();
    expect(startDateError('2026-12-07', 'utc-5', earlyUtc)).toBe(START_DATE_PAST_MESSAGE);
  });

  it('recognises the server refusal', () => {
    expect(isStartDateRefusal({ message: 'Start date must be today or later.' })).toBe(true);
    expect(isStartDateRefusal({ message: 'permission denied' })).toBe(false);
  });
});

describe('version served to customers', () => {
  const now = '2026-12-09T12:00:00.000Z';
  const v1 = { version: 1, effective_from: '2026-11-01T00:00:00Z', effective_until: '2026-12-31T23:59:59Z' };
  const v2Future = { version: 2, effective_from: '2026-12-20T05:00:00.000Z', effective_until: null };

  it('a form published for today is available at once', () => {
    const today = { version: 1, effective_from: businessDateStartIso('2026-12-09', 'utc-5'), effective_until: null };
    expect(pickServedVersion([today], now)).toBe(today);
  });

  it('a future-dated form is not served before its start date and is served from it', () => {
    expect(pickServedVersion([v2Future], now)).toBeNull();
    expect(pickServedVersion([v2Future], '2026-12-20T04:59:59.000Z')).toBeNull();
    expect(pickServedVersion([v2Future], '2026-12-20T05:00:00.000Z')).toBe(v2Future);
  });

  it('keeps V1 for new applications until V2 starts, then uses V2', () => {
    expect(pickServedVersion([v2Future, v1], now)).toBe(v1);
    expect(pickServedVersion([v2Future, v1], '2026-12-21T00:00:00.000Z')).toBe(v2Future);
  });

  it('keeps V1 open until a replacement that starts after month end', () => {
    const monthEnd = '2026-12-31T23:59:59.999Z';
    expect(previousVersionRetireIso(monthEnd, '2027-01-10T05:00:00.000Z')).toBe('2027-01-10T05:00:00.000Z');
    expect(previousVersionRetireIso(monthEnd, '2026-12-20T05:00:00.000Z')).toBe(monthEnd);
    const v1Kept = { ...v1, effective_until: '2027-01-10T05:00:00.000Z' };
    const v2Late = { version: 2, effective_from: '2027-01-10T05:00:00.000Z', effective_until: null };
    expect(pickServedVersion([v2Late, v1Kept], '2027-01-05T12:00:00.000Z')).toBe(v1Kept);
    expect(pickServedVersion([v2Late, v1Kept], '2027-01-10T06:00:00.000Z')).toBe(v2Late);
  });

  it('a published form stays available after its start date', () => {
    expect(isVersionEffective({ effective_from: '2026-01-01T00:00:00Z', effective_until: null }, now)).toBe(true);
  });
});
