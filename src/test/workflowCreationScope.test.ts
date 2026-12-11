import { describe, expect, it } from 'vitest';
import { workflowCreationRegulatorError, workflowCreationScope } from '@/lib/workflowCreationScope';

const input = { regulatorId: 'none', regulators: [{ id: 'r1', name: 'First' }, { id: 'r2', name: 'Second' }], ready: true, failed: false };

describe('explicit workflow creation scope', () => {
  it('requires a regulator even if a browser remembers one', () => {
    expect(workflowCreationRegulatorError(input)).toBe('Please select a regulator.');
  });
  it('accepts a selected manageable regulator', () => {
    expect(workflowCreationRegulatorError({ ...input, regulatorId: 'r2' })).toBeNull();
  });
  it('refuses an unavailable or unmanageable choice', () => {
    expect(workflowCreationRegulatorError({ ...input, regulatorId: 'outside' })).toBe('Please select a regulator you are authorised to manage.');
  });
  it('distinguishes lookup failure from no authority', () => {
    expect(workflowCreationRegulatorError({ ...input, regulators: [], failed: true })).toBe('Unable to load regulator choices. Please retry.');
    expect(workflowCreationRegulatorError({ ...input, regulators: [], ready: false })).toBe('Loading regulator choices…');
    expect(workflowCreationRegulatorError({ ...input, regulators: [] })).toBe('You are not authorised to create workflows for any regulator.');
  });
  it('changing regulator clears every dependent taxonomy selection', () => {
    expect(workflowCreationScope('r2')).toEqual({ regulatorId: 'r2', sectorId: 'none', subSectorId: 'none', categoryId: 'none', serviceId: 'none' });
  });
});