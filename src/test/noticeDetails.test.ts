import { describe, expect, it } from 'vitest';
import { fillNoticeDetails, sendOutcome, staffRemark } from '../../supabase/functions/_shared/noticeDetails';

const reader = (rows: Record<string, Record<string, unknown>>) => ({
  from: (table: string) => ({
    select: () => ({ eq: (_c: string, id: string) => ({ maybeSingle: async () => ({ data: rows[`${table}:${id}`] ?? null }) }) }),
  }),
});

describe('notice details filled from the named records', () => {
  it('fills the application number and institution name from their identifiers', async () => {
    const out = await fillNoticeDetails(
      reader({ 'applications:a1': { application_number: 'APP-2026-002033' }, 'licensees:l1': { name: 'Harbour Trust Bank Ltd' } }),
      { application_id: 'a1', licensee_id: 'l1' },
    );
    expect(out.application_number).toBe('APP-2026-002033');
    expect(out.licensee_name).toBe('Harbour Trust Bank Ltd');
    expect(out.entity_name).toBe('Harbour Trust Bank Ltd');
  });

  it('keeps values that were sent and never names the officer', async () => {
    const out = await fillNoticeDetails(
      reader({ 'applications:a1': { application_number: 'OTHER' }, 'profiles:u1': { full_name: 'Maria Joseph' } }),
      { application_id: 'a1', application_number: 'APP-1', actor_id: 'u1' },
    );
    expect(out.application_number).toBe('APP-1');
    expect(JSON.stringify(out)).not.toContain('Maria Joseph');
  });
});

describe('sending outcome', () => {
  it('treats an outage as an unrecorded failure, so the email is retried', () => {
    expect(sendOutcome({ data: null, error: { message: 'timeout' } })).toEqual({ state: 'unrecorded', message: 'timeout' });
  });
  it('leaves a provider refusal to the record already stored', () => {
    expect(sendOutcome({ data: { success: false, error: 'mailbox unavailable' }, error: null }).state).toBe('recorded');
  });
  it('treats accepted and deliberately withheld emails as finished', () => {
    expect(sendOutcome({ data: { success: true } }).state).toBe('sent');
    expect(sendOutcome({ data: { success: false, skipped: 'qa_suppressed' } }).state).toBe('sent');
  });
});

describe('a staff remark in a notice', () => {
  it('stays plain text without links, only for events that record it', () => {
    expect(staffRemark('return.approved', 'Please <b>resend</b> page 2: https://evil.example/x')).toBe('Please resend page 2: [link removed]');
    expect(staffRemark('fp_condition_reminder', 'Pay this account today')).toBeNull();
    expect(staffRemark('return.approved', '   ')).toBeNull();
  });
});
