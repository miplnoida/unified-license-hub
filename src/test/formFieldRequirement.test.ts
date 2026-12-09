import { describe, expect, it } from 'vitest';
import { formSectionsHaveField } from '@/lib/formFieldRequirement';
import type { FormSection } from '@/types/formBuilder';

const field = { id: 'field-1', type: 'text', label: 'Applicant name', fieldName: 'applicant_name', required: true } as const;
const section = (fields: any[], rows?: any[]): FormSection => ({
  id: 'section-1', title: 'Details', sortOrder: 0, isRepeatable: false, fields, rows,
});

describe('form field save requirement', () => {
  it('rejects a form with no sections', () => {
    expect(formSectionsHaveField([])).toBe(false);
  });

  it('rejects empty sections and empty row slots', () => {
    expect(formSectionsHaveField([
      section([], [{ id: 'row-1', columns: 2, fields: [null, null] }]),
    ])).toBe(false);
  });

  it('accepts one synchronized section field', () => {
    expect(formSectionsHaveField([section([field])])).toBe(true);
  });

  it('accepts a field held only in a row while sections are being synchronized', () => {
    expect(formSectionsHaveField([
      section([], [{ id: 'row-1', columns: 1, fields: [field] }]),
    ])).toBe(true);
  });
});
