import { describe, it, expect } from 'vitest';
import {
  ALL_REGULATORS, NO_REGULATOR, filterWorkflowsByRegulator, normaliseRegulatorFilter,
  workflowListState, workflowRegulatorLabel, workflowRegulatorOptions,
} from '@/lib/workflowListScope';

const regulators = [{ id: 'apex', name: 'Apex' }, { id: 'fsra', name: 'FSRA' }, { id: 'qa', name: 'QA-B1' }];
const workflows = [
  { id: 'w1', regulator_id: 'fsra' }, { id: 'w2', regulator_id: 'fsra' },
  { id: 'w3', regulator_id: 'qa' }, { id: 'w4', regulator_id: null },
];

describe('approval workflows list scope', () => {
  it('shows every readable workflow by default, whatever a browser remembers', () => {
    // No filter in the address = the default, in a browser with or without a remembered regulator.
    const filter = normaliseRegulatorFilter(null, workflows);
    expect(filter).toBe(ALL_REGULATORS);
    expect(filterWorkflowsByRegulator(workflows, filter).map(w => w.id)).toEqual(['w1', 'w2', 'w3', 'w4']);
  });

  it('narrows to one regulator and to workflows with no regulator', () => {
    expect(filterWorkflowsByRegulator(workflows, 'fsra').map(w => w.id)).toEqual(['w1', 'w2']);
    expect(filterWorkflowsByRegulator(workflows, NO_REGULATOR).map(w => w.id)).toEqual(['w4']);
  });

  it('ignores a filter for a regulator that holds no listed workflow', () => {
    expect(normaliseRegulatorFilter('apex', workflows)).toBe(ALL_REGULATORS);
    expect(normaliseRegulatorFilter('unknown', workflows)).toBe(ALL_REGULATORS);
    expect(normaliseRegulatorFilter('qa', workflows)).toBe('qa');
  });

  it('offers only regulators that hold workflows, with counts, no-regulator last', () => {
    expect(workflowRegulatorOptions(workflows, regulators)).toEqual([
      { value: 'fsra', count: 2, label: 'FSRA' },
      { value: 'qa', count: 1, label: 'QA-B1' },
      { value: NO_REGULATOR, count: 1, label: 'No regulator' },
    ]);
  });

  it('labels missing regulators plainly', () => {
    expect(workflowRegulatorLabel(null, regulators)).toBe('No regulator');
    expect(workflowRegulatorLabel('gone', regulators)).toBe('Regulator not available');
  });

  it('never reports a failed or unfinished read as an empty list', () => {
    expect(workflowListState({ loading: true, failed: false, total: 0, visible: 0 })).toBe('loading');
    expect(workflowListState({ loading: false, failed: true, total: 0, visible: 0 })).toBe('error');
    expect(workflowListState({ loading: true, failed: true, total: 0, visible: 0 })).toBe('error');
    expect(workflowListState({ loading: false, failed: false, total: 0, visible: 0 })).toBe('empty');
    expect(workflowListState({ loading: false, failed: false, total: 4, visible: 0 })).toBe('filtered-empty');
    expect(workflowListState({ loading: false, failed: false, total: 4, visible: 2 })).toBe('list');
  });
});
