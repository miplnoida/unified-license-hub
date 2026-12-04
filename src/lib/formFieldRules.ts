import type { ConditionalRule, FormField, FormSection } from '@/types/formBuilder';
import { isDisplayOnlyFieldType } from '@/lib/registrationDisplayTypes';

/**
 * The form's own show/hide/require rules. The server routine
 * `form_missing_required_items` applies the same rules; the shared samples in
 * `src/test/fixtures/formMissingItemsParity.json` are asserted on both sides.
 */
export function evaluateCondition(rule: ConditionalRule, formData: Record<string, unknown>, allFields: FormField[]): boolean {
  const watchedField = allFields.find(f => f.id === rule.fieldId);
  if (!watchedField) return false;
  const value = formData[watchedField.fieldName] ?? '';
  const strVal = String(value);

  switch (rule.operator) {
    case 'equals': return strVal === rule.value;
    case 'not_equals': return strVal !== rule.value;
    case 'contains': return strVal.includes(rule.value || '');
    case 'not_contains': return !strVal.includes(rule.value || '');
    case 'is_empty': return !strVal;
    case 'is_not_empty': return !!strVal;
    case 'greater_than': return Number(strVal) > Number(rule.value || 0);
    case 'less_than': return Number(strVal) < Number(rule.value || 0);
    default: return false;
  }
}

export function isFieldVisible(field: FormField, formData: Record<string, unknown>, allFields: FormField[]): boolean {
  if (!field.conditionalLogic?.length) return true;
  for (const rule of field.conditionalLogic) {
    const result = evaluateCondition(rule, formData, allFields);
    if (rule.action === 'show' && !result) return false;
    if (rule.action === 'hide' && result) return false;
  }
  return true;
}

export function isFieldRequired(field: FormField, formData: Record<string, unknown>, allFields: FormField[]): boolean {
  if (isDisplayOnlyFieldType(field.type)) return false;
  let required = field.required;
  if (field.conditionalLogic) {
    for (const rule of field.conditionalLogic) {
      const result = evaluateCondition(rule, formData, allFields);
      if (rule.action === 'require' && result) required = true;
      if (rule.action === 'unrequire' && result) required = false;
    }
  }
  return required;
}

export function isAnswerEmpty(val: unknown): boolean {
  return val === undefined || val === null || val === '' || (Array.isArray(val) && val.length === 0);
}

export interface MissingRequiredItem {
  sectionId: string;
  sectionTitle: string;
  fieldName: string;
  label: string;
  kind: 'field' | 'document';
}

/**
 * Mandatory items with no answer across a whole form. Repeatable and hidden
 * sections are reported in `notEvaluated` and never contribute missing items.
 */
export function missingRequiredItems(
  sections: FormSection[],
  formData: Record<string, unknown>,
): { missing: MissingRequiredItem[]; notEvaluated: string[] } {
  const allFields = sections.flatMap((s) => s.fields || []);
  const missing: MissingRequiredItem[] = [];
  const notEvaluated: string[] = [];

  for (const section of sections) {
    const fields = section.fields || [];
    if (section.isRepeatable === true || section.isVisible === false) {
      const hasMandatory = fields.some(
        (f) => !isDisplayOnlyFieldType(f.type)
          && (f.required === true || (f.conditionalLogic || []).some((r) => r.action === 'require')),
      );
      if (hasMandatory) notEvaluated.push(section.title);
      continue;
    }
    for (const field of fields) {
      if (!isFieldVisible(field, formData, allFields)) continue;
      if (!isFieldRequired(field, formData, allFields)) continue;
      if (!isAnswerEmpty(formData[field.fieldName])) continue;
      missing.push({
        sectionId: section.id,
        sectionTitle: section.title,
        fieldName: field.fieldName,
        label: field.label || field.fieldName,
        kind: field.type === 'file' ? 'document' : 'field',
      });
    }
  }
  return { missing, notEvaluated };
}
