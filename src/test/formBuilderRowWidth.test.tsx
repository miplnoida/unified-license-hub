import { render, screen } from '@testing-library/react';
import { describe, expect, it, vi } from 'vitest';
import { FormBuilderFieldProperties } from '@/components/form-builder/FieldProperties';
import type { FormField } from '@/types/formBuilder';

vi.mock('@/hooks/useMasterData', () => ({ useMasterDataTypes: () => ({ data: [] }) }));

const field: FormField = {
  id: 'legal-name',
  type: 'text',
  label: 'Legal Business Name',
  fieldName: 'legal_business_name',
  required: false,
  // Old saved forms can contain this legacy value. Their row layout wins.
  colSpan: 2,
};

function properties(rowColumns: 1 | 2 | 3 | 4) {
  return (
    <FormBuilderFieldProperties
      selectedField={field}
      allFields={[field]}
      rowColumns={rowColumns}
      onUpdateField={vi.fn()}
    />
  );
}

describe('form builder row width', () => {
  it('shows full width for a one-column row even when the saved legacy width is half', () => {
    render(properties(1));
    expect(screen.getByRole('textbox', { name: 'Width' })).toHaveValue('Full (1 per row)');
  });

  it.each([
    [2, '1/2 (2 per row)'],
    [3, '1/3 (3 per row)'],
    [4, '1/4 (4 per row)'],
  ] as const)('follows a %i-column row instead of the legacy field width', (rowColumns, width) => {
    render(properties(rowColumns));
    expect(screen.getByRole('textbox', { name: 'Width' })).toHaveValue(width);
  });
});
