import { describe, expect, it } from 'vitest';
import fixtures from './fixtures/formMissingItemsParity.json';
import { missingRequiredItems } from '@/lib/formFieldRules';
import type { FormSection } from '@/types/formBuilder';

/**
 * The same samples are asserted against the server routine
 * `form_missing_required_items` inside migration 0072 (the migration aborts on
 * any mismatch), so a passing run here means the browser's mandatory-item rules
 * and the server's agree on every sample.
 */
describe('mandatory items: browser rules match the server samples', () => {
  const samples = fixtures as unknown as Array<{ name: string; sections: FormSection[]; data: Record<string, unknown>; missing: string[]; notEvaluated: string[] }>;
  for (const sample of samples) {
    it(sample.name, () => {
      const result = missingRequiredItems(sample.sections, sample.data);
      expect(result.missing.map((m) => m.fieldName)).toEqual(sample.missing);
      expect(result.notEvaluated).toEqual(sample.notEvaluated);
    });
  }

  it('labels an unanswered upload as a document', () => {
    const sample = samples[1];
    const result = missingRequiredItems(sample.sections, sample.data);
    expect(result.missing.find((m) => m.fieldName === 'certificate')?.kind).toBe('document');
    expect(result.missing.find((m) => m.fieldName === 'legal_name')?.kind).toBe('field');
  });
});
