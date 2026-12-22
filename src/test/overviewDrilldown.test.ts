import { describe, expect, it } from 'vitest';
import { drilldownFiltersFor } from '@/pages/reports/services/overviewReturnWidgets';

const widget = (metricConfig: any, drilldownFilters: any) => ({ metricConfig, drilldownFilters } as any);

describe('overview figure drill-down', () => {
  it('opens the same statuses the figure counted, not a separately stored status', () => {
    const w = widget({ type: 'count', filter: { status_in: ['pending', 'submitted', 'in_review'] } }, { status: 'pending' });
    expect(drilldownFiltersFor(w)).toEqual({ status: ['pending', 'submitted', 'in_review'] });
  });
  it('keeps a single-status figure and other stored filters', () => {
    const w = widget({ type: 'count', filter: { status: 'active' } }, { status: 'active', regulator: 'r1' });
    expect(drilldownFiltersFor(w)).toEqual({ status: 'active', regulator: 'r1' });
  });
  it('adds nothing when the figure has no status rule', () => {
    expect(drilldownFiltersFor(widget({ type: 'count' }, {}))).toEqual({});
  });
});
