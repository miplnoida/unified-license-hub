import { describe, expect, it } from 'vitest';
import { applicationFormTemplateIds } from '@/lib/applicationFormSet';

describe('forms an application holds', () => {
  it('counts a form the applicant filled even when the stored list is empty', () => {
    expect(applicationFormTemplateIds({ form_template_ids: [], form_version_ids: { t1: 'v3' } })).toEqual(['t1']);
  });
  it('keeps the stored list and does not repeat a form', () => {
    expect(applicationFormTemplateIds({ form_template_ids: ['t1', 't2'], form_version_ids: { t1: 'v3' } })).toEqual(['t1', 't2']);
  });
  it('has no forms when nothing is stored or pinned', () => {
    expect(applicationFormTemplateIds({ form_version_ids: { t1: '' } })).toEqual([]);
    expect(applicationFormTemplateIds(null)).toEqual([]);
  });
});
