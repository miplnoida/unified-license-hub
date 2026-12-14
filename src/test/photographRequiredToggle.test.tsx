import { useState } from 'react';
import { fireEvent, render, screen } from '@testing-library/react';
import { describe, expect, it, vi } from 'vitest';
import { FormBuilderFieldProperties } from '@/components/form-builder/FieldProperties';
import type { FormField } from '@/types/formBuilder';

vi.mock('@/hooks/useMasterData', () => ({ useMasterDataTypes: () => ({ data: [] }) }));

describe('photograph upload requirement', () => {
  it('lets a form designer turn the photograph requirement on and off without changing upload settings', () => {
    const onUpdate = vi.fn();
    const photograph: FormField = {
      id: 'photograph', type: 'file', label: 'Photograph', fieldName: 'photograph', required: false,
      validation: { allowedTypes: ['.jpg,.jpeg', '.png'] },
    };
    function Editor() {
      const [field, setField] = useState(photograph);
      return <FormBuilderFieldProperties selectedField={field} allFields={[field]} rowColumns={1} onUpdateField={(id, updates) => {
        onUpdate(id, updates);
        setField(previous => ({ ...previous, ...updates }));
      }} />;
    }
    render(<Editor />);
    fireEvent.click(screen.getByRole('switch', { name: 'Required' }));
    expect(onUpdate).toHaveBeenLastCalledWith('photograph', { required: true });
    fireEvent.click(screen.getByRole('switch', { name: 'Required' }));
    expect(onUpdate).toHaveBeenLastCalledWith('photograph', { required: false });
  });
});