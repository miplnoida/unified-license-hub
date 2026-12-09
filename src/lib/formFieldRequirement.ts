import type { FormSection } from '@/types/formBuilder';

export const FORM_FIELDS_REQUIRED_MESSAGE = 'Please add at least one field before saving the form.';

/** Accept either synchronized section fields or their row-based source. */
export function formSectionsHaveField(sections: FormSection[]): boolean {
  return sections.some((section) =>
    section.fields.some(Boolean)
    || (section.rows || []).some((row) => row.fields.some(Boolean)),
  );
}
