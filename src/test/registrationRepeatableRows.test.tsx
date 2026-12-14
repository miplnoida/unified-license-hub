import { render } from '@testing-library/react';
import { describe, expect, it, vi } from 'vitest';
import { RegistrationStepRenderer } from '@/components/registration/RegistrationStepRenderer';
import type { RegField, RegStep } from '@/types/registrationForm';

vi.mock('@tanstack/react-query', () => ({ useQuery: () => ({ data: [] }) }));
vi.mock('@/hooks/useMasterConfig', () => ({
  useSectors: () => ({ data: [] }),
  useSubSectors: () => ({ data: [] }),
  useCategories: () => ({ data: [] }),
}));
vi.mock('@/hooks/useMasterData', () => ({ useActiveMasterItems: () => ({ data: [] }) }));

const field = (id: string, label: string): RegField => ({
  id,
  type: 'text',
  label,
  fieldName: id,
  required: false,
});

describe('repeatable registration row layout', () => {
  it('keeps each configured row separate inside every repeated entry', () => {
    const step: RegStep = {
      id: 'addresses',
      title: 'Addresses',
      isRepeatable: true,
      rows: [
        { id: 'row-a', columns: [{ span: 6, field: field('first', 'First address') }] },
        { id: 'row-b', columns: [{ span: 6, field: field('second', 'Second address') }] },
      ],
    };

    const { container } = render(
      <RegistrationStepRenderer
        step={step}
        data={{}}
        errors={{}}
        onChange={vi.fn()}
      />,
    );

    const rows = container.querySelectorAll('[data-registration-row]');
    expect(rows).toHaveLength(2);
    expect(rows[0]).toHaveAttribute('data-registration-row', 'row-a');
    expect(rows[0].textContent).toContain('First address');
    expect(rows[0].textContent).not.toContain('Second address');
    expect(rows[1]).toHaveAttribute('data-registration-row', 'row-b');
    expect(rows[1].textContent).toContain('Second address');
  });
});
