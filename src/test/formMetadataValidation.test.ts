import { describe, expect, it } from 'vitest';
import { formMetadataErrors, requireFormMetadata } from '@/lib/formMetadataValidation';

const complete = { form_type: 'pre_license', name: 'Licence application', sector_id: 'sector-1', sub_sector_id: 'sub-1', category_id: 'category-1' };

describe('form creation required selections', () => {
  it.each(['pre_license', 'post_license', 'returns', 'registration', 'internal_license_action', 'internal', 'fit_and_proper'])('rejects name-only %s forms', form_type => {
    expect(formMetadataErrors({ form_type, name: 'Licence application' })).toEqual({
      sector_id: 'Please select a sector.', sub_sector_id: 'Please select a sub-sector.', category_id: 'Please select a category.',
    });
  });
  it.each(['sector_id', 'sub_sector_id', 'category_id'] as const)('rejects each missing %s independently', key => {
    expect(formMetadataErrors({ ...complete, [key]: '' })).toHaveProperty(key);
    expect(() => requireFormMetadata({ ...complete, [key]: '' })).toThrow('Please select');
  });
  it.each([null, undefined, '', '   ', 'none'])('refuses an unselected category represented as %s', category_id => {
    expect(formMetadataErrors({ ...complete, category_id }).category_id).toBe('Please select a category.');
  });
  it('allows complete metadata without an optional service', () => {
    expect(formMetadataErrors(complete)).toEqual({});
    expect(() => requireFormMetadata(complete)).not.toThrow();
  });
  it('still rejects a whitespace-only name', () => {
    expect(formMetadataErrors({ ...complete, name: '   ' })).toEqual({ name: 'Please enter a form name.' });
  });
  it('refuses legacy internal saves without mandatory selections', () => {
    expect(() => requireFormMetadata({ form_type: 'internal', name: 'Internal checklist' })).toThrow('Please select a sector.');
  });
  it('checks taxonomy before a multi-sheet import which supplies its own names', () => {
    expect(formMetadataErrors({ ...complete, name: '' }, false)).toEqual({});
    expect(formMetadataErrors({ ...complete, name: '', category_id: '' }, false)).toEqual({ category_id: 'Please select a category.' });
  });
});