import { describe, expect, it } from 'vitest';
import { formatDateOnly, formatDateTime } from '@/lib/datetime';
import { computeWorkflowSLA } from '@/hooks/useWorkflowSLA';

describe('registration review and SLA date format', () => {
  it('uses yyyy-mm-dd for the reported submission date and timestamp', () => {
    const submitted = new Date(2026, 11, 3, 9, 5);
    expect(formatDateOnly(submitted)).toBe('2026-12-03');
    expect(formatDateTime(submitted)).toBe('2026-12-03, 09:05 am');
  });

  it('formats SLA deadlines the same way without changing the deadline instant', () => {
    const started = new Date(2026, 11, 3, 9, 5);
    const result = computeWorkflowSLA({ startedAt: started.toISOString(), slaHours: 24 }, started);
    expect(result.deadline).toBe(new Date(started.getTime() + 24 * 60 * 60 * 1000).toISOString());
    expect(formatDateTime(result.deadline)).toBe(formatDateTime(new Date(started.getTime() + 24 * 60 * 60 * 1000)));
    expect(formatDateTime(result.deadline)).toMatch(/^2026-12-04, \d{2}:05 (am|pm)$/);
  });

  it('shows an unavailable placeholder for missing or invalid evidence timestamps', () => {
    expect(formatDateTime(null)).toBe('—');
    expect(formatDateTime('not-a-date')).toBe('—');
  });
});