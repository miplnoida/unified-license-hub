import { describe, expect, it } from 'vitest';
import { evaluateComplaintMetric, ruleIsDue } from '../../supabase/functions/_shared/conductRuleEval';
import { heldNoticeIds, isOverdueReminderDay } from '../../supabase/functions/_shared/overdueReminder';

const now = new Date('2026-12-26T10:00:00Z');
const complaint = (over: Record<string, unknown>) => ({
  id: Math.random().toString(), licensee_id: 'bank', product_id: 'loan', channel_id: 'branch',
  complaint_type_id: 'fees', status: 'submitted', created_at: '2026-12-20T00:00:00Z', ...over,
}) as never;

describe('conduct monitoring schedule', () => {
  it('runs a daily rule once a day and a weekly rule once a week', () => {
    expect(ruleIsDue('daily', '2026-12-26T09:20:00Z', now)).toBe(false);
    expect(ruleIsDue('daily', '2026-12-25T09:20:00Z', now)).toBe(true);
    expect(ruleIsDue('weekly', '2026-12-22T09:20:00Z', now)).toBe(false);
    expect(ruleIsDue('weekly', '2026-12-19T09:20:00Z', now)).toBe(true);
    expect(ruleIsDue('daily', null, now)).toBe(true);
  });
  it('never starts an on-demand rule by itself', () => {
    expect(ruleIsDue('on_demand', null, now)).toBe(false);
  });
});

describe('conduct monitoring measures', () => {
  const rule = (over: Record<string, unknown>) => ({ threshold_value: 2, comparison_operator: '>=', lookback_days: 30, ...over });
  it('counts only unfinished complaints inside the window, per product', () => {
    const out = evaluateComplaintMetric(rule({ metric: 'open_complaints_rolling', scope: 'product' }), [
      complaint({}), complaint({}), complaint({ status: 'closed' }), complaint({ created_at: '2026-10-01T00:00:00Z' }),
    ], new Map(), now);
    expect(out).toHaveLength(1);
    expect(out[0]).toMatchObject({ matched: true, entity_id: 'bank', product_id: 'loan', metrics: { count: 2 } });
  });
  it('counts a complaint after remediation only when it came after the action was completed', () => {
    const out = evaluateComplaintMetric(rule({ metric: 'post_remediation_complaint_count' }), [
      complaint({ created_at: '2026-12-10T00:00:00Z' }), complaint({ created_at: '2026-12-20T00:00:00Z' }),
    ], new Map([['bank', '2026-12-15T00:00:00Z']]), now);
    expect(out[0]).toMatchObject({ matched: false, metrics: { count: 1 } });
  });
  it('refuses a measure it cannot calculate instead of reporting no match', () => {
    expect(() => evaluateComplaintMetric(rule({ metric: 'made_up' }), [], new Map(), now)).toThrow(/cannot be calculated/);
  });
});

describe('overdue reminders', () => {
  it('go out the day after the due date and then weekly', () => {
    expect([0, -1, -2, -7, -8, -15].map(isOverdueReminderDay)).toEqual([false, true, false, false, true, true]);
  });
  it('stop the job when the held notices cannot be read', async () => {
    const admin = { from: () => ({ select: () => ({ eq: () => ({ eq: () => Promise.resolve({ data: null, error: { message: 'down' } }) }) }) }) };
    await expect(heldNoticeIds(admin, 'x')).rejects.toThrow(/could not be read/);
  });
});
