import { describe, expect, it, vi } from 'vitest';
import { render, screen } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { RegistrationStepRenderer } from '@/components/registration/RegistrationStepRenderer';
import { withoutCredentialFields } from '@/lib/registrationEmail';
import { effectiveRegistrationAddresses } from '@/lib/registrationUpdateFlow';
import type { RegStep } from '@/types/registrationForm';

const rpc = vi.hoisted(() => vi.fn(async () => ({ data: true, error: null })));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc, functions: { invoke: vi.fn(async () => ({ data: null, error: null })) } } }));

const col = (field: Record<string, unknown>) => ({ span: 6, field: { id: String(field.fieldName), ...field } });
const step = {
  id: 's', title: 'Principal Point of Contact', rows: [
    { id: 'r1', columns: [
      col({ fieldName: 'email', label: 'Email Address', type: 'email', required: true, validation: { uniqueEmail: true } }),
    ] },
    { id: 'r2', columns: [col({ fieldName: 'password', label: 'Password', type: 'password', required: true }), col({ fieldName: 'confirm_password', label: 'Confirm Password', type: 'password', required: true })] },
  ],
} as unknown as RegStep;

describe('correcting a returned registration', () => {
  it('does not ask for the account password again and keeps every other answer', () => {
    const shown = withoutCredentialFields(step);
    expect(shown.rows.flatMap((r) => r.columns.map((c) => c.field?.fieldName))).toEqual(['email']);
    expect(step.rows).toHaveLength(2);
  });

  it('never calls the registration’s own email address a duplicate', async () => {
    render(<QueryClientProvider client={new QueryClient()}><RegistrationStepRenderer step={withoutCredentialFields(step)} data={{ email: 'h.marquis@example.com' }} errors={{}} onChange={vi.fn()} savedData={{ email: 'h.marquis@example.com' }} /></QueryClientProvider>);
    await new Promise((r) => setTimeout(r, 700));
    expect(rpc).not.toHaveBeenCalledWith('check_primary_user_email_exists', expect.anything());
    expect(screen.queryByText(/already in use/i)).toBeNull();
  });
});

describe('a corrected address reaches the registration record', () => {
  const loaded = { street: '14 Micoud Street', city: 'c', state: 's', country: 'x' };
  const form = { mailingAddress: loaded, physicalAddress: loaded, sameAsMailing: true };
  it('uses the corrected answer of a designed form for both addresses when they are the same', () => {
    const r = effectiveRegistrationAddresses({ mailing_street: '41 Micoud Street', mailing_city: 'c', mailing_country: 'x', same_as_mailing: true, physical_street: '14 Micoud Street' }, form);
    expect(r.mailing.street).toBe('41 Micoud Street');
    expect(r.physical.street).toBe('41 Micoud Street');
  });
  it('keeps a different physical address, and the built-in fields when the form has none', () => {
    expect(effectiveRegistrationAddresses({ mailing_street: '41 Micoud Street', physical_street: '2 Bay Street' }, form).physical.street).toBe('2 Bay Street');
    expect(effectiveRegistrationAddresses({}, form).mailing.street).toBe('14 Micoud Street');
  });
});
