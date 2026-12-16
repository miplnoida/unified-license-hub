import { describe, expect, it } from 'vitest';
import { partitionAppealRecords } from '@/lib/licenseAppeals';

const now = new Date('2026-12-16T00:00:00Z');
const refusal = (id: string, rejected_at: string) => ({ id, rejected_at, updated_at: null });

describe('My Appeals history', () => {
  it('keeps every lodged appeal in History, whatever its status or age', () => {
    const appeals = [
      { id: '1', status: 'submitted', application_id: 'a' },
      { id: '2', status: 'decided', application_id: 'b' },
      { id: '3', status: 'withdrawn', application_id: 'c' },
    ];
    const out = partitionAppealRecords(appeals, [refusal('b', '2025-01-01T00:00:00Z')], now);
    expect(out.historyAppeals.map((a) => a.id)).toEqual(['1', '2', '3']);
    expect(out.currentAppeals.map((a) => a.id)).toEqual(['1']);
    expect(out.lapsed).toEqual([]);
    expect(out.appealable).toEqual([]);
  });

  it('moves a refusal to History once its 30-day window has ended', () => {
    const out = partitionAppealRecords(
      [],
      [refusal('inside', '2026-11-20T00:00:00Z'), refusal('ended', '2026-11-10T00:00:00Z')],
      now,
    );
    expect(out.appealable.map((r) => r.id)).toEqual(['inside']);
    expect(out.lapsed.map((r) => r.id)).toEqual(['ended']);
  });
});
