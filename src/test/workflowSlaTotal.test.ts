import { describe, expect, it } from 'vitest';
import { configuredWorkflowSla } from '@/lib/workflowSlaTotal';
import { computeWorkflowSLA } from '@/hooks/useWorkflowSLA';

describe('configured workflow SLA versus elapsed time', () => {
  it('keeps a 72-hour budget separate from eight hours consumed', () => {
    expect(configuredWorkflowSla([{ id: 'initial', sla_hours: 72 }], []).hours).toBe(72);
    const clock = computeWorkflowSLA({ startedAt: '2026-12-09T00:00:00Z', slaHours: 72 }, new Date('2026-12-09T08:00:00Z'));
    expect(clock.remainingHours).toBe(64);
    expect(clock.percentConsumed).toBeCloseTo(100 * 8 / 72);
    expect(clock.label).toBe('2d 16h left');
  });
  it('totals all configured steps rather than elapsed step durations', () => {
    expect(configuredWorkflowSla([{ id: 'initial', sla_hours: 72 }, { id: 'final', sla_hours: 24 }], []).hours).toBe(96);
  });
  it('uses the latest persisted stage duration matching the step clock', () => {
    expect(configuredWorkflowSla([{ id: 'initial', sla_hours: 48 }], [
      { step_id: 'initial', sla_hours: 24, started_at: '2026-12-08T00:00:00Z' },
      { step_id: 'initial', sla_hours: 72, started_at: '2026-12-09T00:00:00Z' },
    ]).hours).toBe(72);
  });
  it('does not display a partial total when a step has no SLA', () => {
    expect(configuredWorkflowSla([{ id: 'initial', sla_hours: 72 }, { id: 'final', sla_hours: null }], [])).toEqual({ hours: null, stepCount: 2, hasMissingSla: true });
  });
});