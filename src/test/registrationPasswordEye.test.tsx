import { fireEvent, render, screen } from '@testing-library/react';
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

const field = (id: string, label: string, type: RegField['type']): RegField => ({
  id, type, label, fieldName: id, required: true,
});

describe('designer-built registration password fields', () => {
  it('give Password and Confirm Password their own show/hide button', () => {
    const step: RegStep = {
      id: 'contact',
      title: 'Principal Point of Contact',
      rows: [
        { id: 'r1', columns: [{ span: 12, field: field('password', 'Password', 'password') }] },
        { id: 'r2', columns: [{ span: 12, field: field('confirm_password', 'Confirm Password', 'confirm_password') }] },
      ],
    };
    render(
      <RegistrationStepRenderer
        step={step}
        data={{ password: 'Harbour Lane 42!', confirm_password: 'Harbour Lane 42!' }}
        errors={{}}
        onChange={vi.fn()}
      />,
    );
    const password = screen.getByLabelText('Password') as HTMLInputElement;
    const confirm = screen.getByLabelText('Confirm Password') as HTMLInputElement;
    const eyes = screen.getAllByRole('button', { name: 'Show password' });
    expect(eyes).toHaveLength(2);
    expect(password.type).toBe('password');

    fireEvent.click(eyes[0]);
    expect(password.type).toBe('text');
    expect(confirm.type).toBe('password');
    expect(password.value).toBe('Harbour Lane 42!');

    fireEvent.click(screen.getByRole('button', { name: 'Hide password' }));
    expect(password.type).toBe('password');
  });
});
