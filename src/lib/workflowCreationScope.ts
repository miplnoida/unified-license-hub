import type { RegulatorOption } from '@/lib/workingRegulator';

export function workflowCreationRegulatorError(input: {
  regulatorId: string;
  regulators: RegulatorOption[];
  ready: boolean;
  failed: boolean;
}): string | null {
  if (input.failed) return 'Unable to load regulator choices. Please retry.';
  if (!input.ready) return 'Loading regulator choices…';
  if (input.regulators.length === 0) return 'You are not authorised to create workflows for any regulator.';
  if (!input.regulatorId || input.regulatorId === 'none') return 'Please select a regulator.';
  if (!input.regulators.some(r => r.id === input.regulatorId)) return 'Please select a regulator you are authorised to manage.';
  return null;
}

export function workflowCreationScope(regulatorId: string) {
  return { regulatorId, sectorId: 'none', subSectorId: 'none', categoryId: 'none', serviceId: 'none' };
}