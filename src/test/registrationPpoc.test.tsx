import { beforeEach, describe, expect, it, vi } from 'vitest';
import { fireEvent, render, screen } from '@testing-library/react';
import PpocTab from '@/components/entity-detail/PpocTab';
import { registrationPpocDetails } from '@/lib/registrationPpoc';

const invoke = vi.fn();
vi.mock('@/integrations/supabase/client', () => ({
  supabase: { functions: { invoke: (...args: unknown[]) => invoke(...args) } },
}));

const REGISTRATION = {
  first_name: 'Marcus',
  last_name: 'Felix',
  email: 'marcus.felix@qa.olras.invalid',
  telephone: '7584547712',
  registration_reference: 'REG-2026-000003',
  entity_specific_data: {
    first_name: 'Older name',
    last_name: 'Older surname',
    email: 'older-address@qa.olras.invalid',
    telephone: '0000000000',
    password: 'credential-marker',
    confirm_password: 'credential-marker',
  },
};

describe('registration PPOC details', () => {
  beforeEach(() => invoke.mockReset());

  it('selects the canonical registration values and no credentials or other answers', () => {
    const details = registrationPpocDetails(REGISTRATION);
    expect(details).toEqual({
      firstName: 'Marcus',
      lastName: 'Felix',
      email: 'marcus.felix@qa.olras.invalid',
      telephone: '7584547712',
      registrationReference: 'REG-2026-000003',
    });
    expect(JSON.stringify(details)).not.toContain('credential-marker');
  });

  it('uses matching saved answers only when an older row lacks a top-level value', () => {
    expect(registrationPpocDetails({
      first_name: '',
      last_name: null,
      email: 'marcus.felix@qa.olras.invalid',
      entity_specific_data: { first_name: 'Marcus', last_name: 'Felix', telephone: '7584547712' },
    })).toEqual({
      firstName: 'Marcus',
      lastName: 'Felix',
      email: 'marcus.felix@qa.olras.invalid',
      telephone: '7584547712',
      registrationReference: '',
    });
  });

  it('distinguishes a missing registration from a failed read', async () => {
    invoke.mockResolvedValueOnce({ data: { registration: null }, error: null });
    render(<PpocTab entityId="71b56912-31a0-4c7f-b1fd-3e68167ad3df" entityName="Vieux Fort Remittance Services Ltd" />);
    expect(await screen.findByText('No registration is linked to this institution.')).toBeInTheDocument();
  });

  it('offers retry after a failed read and then renders only the selected contact details', async () => {
    invoke
      .mockResolvedValueOnce({ data: { error: 'REGISTRATION_READ_UNAVAILABLE' }, error: null })
      .mockResolvedValueOnce({ data: { registration: REGISTRATION }, error: null });

    render(<PpocTab entityId="71b56912-31a0-4c7f-b1fd-3e68167ad3df" entityName="Vieux Fort Remittance Services Ltd" />);
    expect(await screen.findByRole('alert')).toHaveTextContent('REGISTRATION_READ_UNAVAILABLE');

    fireEvent.click(screen.getByRole('button', { name: 'Try again' }));
    expect(await screen.findByText('Marcus')).toBeInTheDocument();
    expect(screen.getByText('Felix')).toBeInTheDocument();
    expect(screen.getByText('marcus.felix@qa.olras.invalid')).toBeInTheDocument();
    expect(screen.getByText('7584547712')).toBeInTheDocument();
    expect(screen.getByText('REG-2026-000003')).toBeInTheDocument();
    expect(screen.queryByText('credential-marker')).not.toBeInTheDocument();
    expect(invoke).toHaveBeenLastCalledWith('get-licensee-registration', {
      body: {
        entity_id: '71b56912-31a0-4c7f-b1fd-3e68167ad3df',
        name: 'Vieux Fort Remittance Services Ltd',
      },
    });
  });
});
