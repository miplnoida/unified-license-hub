import { describe, expect, it } from 'vitest';
import { describeAnnualPlanRefusal, planWorkload, priorityForRating, scheduleBucket, suggestedEngagement, validateAnnualPlanDraft } from '@/lib/annualPlan';

const activity = { entity_id: 'e1', entity_name: 'Windward Trust Bank', engagement_type: 'FULL_SCOPE_ONSITE', owner_id: 'u1', planned_days: '20', due_date: '2027-06-30' };
const draft = { periodLabel: '2027', title: 'Annual plan 2027', objective: 'Risk-based coverage of banks', startDate: '2027-01-01', targetCompletion: '2027-12-31', activities: [activity] };

describe('annual plan priority follows the published rating', () => {
  it('maps 4 and 5 to high, 3 to planned, 1 and 2 to monitor', () => {
    expect(priorityForRating('4 - Marginal')).toBe('HIGH');
    expect(priorityForRating('5 - Unsatisfactory')).toBe('HIGH');
    expect(priorityForRating('3 - Fair')).toBe('PLANNED');
    expect(priorityForRating('2 - Satisfactory')).toBe('MONITOR');
    expect(priorityForRating('1 - Strong')).toBe('MONITOR');
  });
  it('gives no priority without a readable rating', () => {
    expect(priorityForRating(null)).toBeNull();
    expect(priorityForRating('Unrated')).toBeNull();
  });
  it('suggests the activity from the priority', () => {
    expect(suggestedEngagement('HIGH')).toBe('FULL_SCOPE_ONSITE');
    expect(suggestedEngagement('PLANNED')).toBe('TARGETED_ONSITE');
    expect(suggestedEngagement('MONITOR')).toBe('OFFSITE_REVIEW');
  });
});

describe('annual plan draft checks', () => {
  it('accepts a complete draft', () => {
    expect(validateAnnualPlanDraft(draft)).toEqual([]);
  });
  it('refuses a missing officer, zero days and a due date outside the period', () => {
    const errors = validateAnnualPlanDraft({ ...draft, activities: [{ ...activity, owner_id: '', planned_days: '0', due_date: '2028-01-15' }] });
    expect(errors).toHaveLength(3);
  });
  it('refuses a plan with no institution and a bad year', () => {
    const errors = validateAnnualPlanDraft({ ...draft, periodLabel: '27', activities: [] });
    expect(errors).toContain('Include at least one institution in the plan.');
    expect(errors).toContain('Enter the plan year as four digits.');
  });
});

describe('workload and schedule', () => {
  it('sums planned days per officer and leaves cancelled activities out', () => {
    const rows = planWorkload([
      { owner_id: 'a', owner_name: 'Officer A', planned_days: 20, status: 'PENDING', bucket: 'OVERDUE' },
      { owner_id: 'a', owner_name: 'Officer A', planned_days: 5, status: 'COMPLETED', bucket: 'COMPLETED' },
      { owner_id: 'b', owner_name: 'Officer B', planned_days: 10, status: 'PENDING', bucket: 'SCHEDULED' },
      { owner_id: 'b', owner_name: 'Officer B', planned_days: 99, status: 'CANCELLED', bucket: 'CANCELLED' },
    ]);
    expect(rows).toEqual([
      { owner_id: 'a', owner_name: 'Officer A', activities: 2, open: 1, overdue: 1, planned_days: 25 },
      { owner_id: 'b', owner_name: 'Officer B', activities: 1, open: 1, overdue: 0, planned_days: 10 },
    ]);
  });
  it('buckets by status and due date', () => {
    expect(scheduleBucket('PENDING', '2026-12-01', '2026-12-22')).toBe('OVERDUE');
    expect(scheduleBucket('IN_PROGRESS', '2026-12-22', '2026-12-22')).toBe('SCHEDULED');
    expect(scheduleBucket('COMPLETED', '2026-12-01', '2026-12-22')).toBe('COMPLETED');
    expect(scheduleBucket('CANCELLED', '2026-12-01', '2026-12-22')).toBe('CANCELLED');
  });
});

describe('plan refusals in plain words', () => {
  it('explains a missing published rating and names the institution', () => {
    expect(describeAnnualPlanRefusal('risk_rating_missing: Old Road Savings has no published risk rating'))
      .toBe('The plan cannot be created: Old Road Savings has no published risk rating. Publish a risk rating for that institution first.');
  });
  it('explains separation of duties on a change decision', () => {
    expect(describeAnnualPlanRefusal('not_authorized: the officer who requested the change cannot decide it'))
      .toBe('A plan change must be decided by a different officer from the one who requested it.');
  });
});
