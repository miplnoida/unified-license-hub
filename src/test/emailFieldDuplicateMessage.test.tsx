import { describe, expect, it, vi, beforeEach } from 'vitest';
import { render, screen, waitFor } from '@testing-library/react';
import { EMAIL_ALREADY_IN_USE_MESSAGE, emailStatusRepeatsFormError } from '@/lib/emailFieldConfig';

const rpc = vi.fn();
const invoke = vi.fn();
vi.mock('@/integrations/supabase/client', () => ({
  supabase: { rpc: (...a: unknown[]) => rpc(...a), functions: { invoke: (...a: unknown[]) => invoke(...a) } },
}));

import { EmailFieldControl } from '@/components/forms/EmailFieldControl';

const settings = { requireVerification: false, requireUniqueness: true };
const field = (extra = {}) => <EmailFieldControl fieldKey="email" value="taken@example.com" onChange={() => {}} settings={settings} {...extra} />;

describe('an address that already has an account', () => {
  beforeEach(() => { rpc.mockReset(); invoke.mockReset(); });

  it('is never revealed to someone who has not verified the address', async () => {
    invoke.mockResolvedValue({ data: { verified: false }, error: null });
    render(field());
    await waitFor(() => expect(invoke).toHaveBeenCalled(), { timeout: 3000 });
    expect(screen.queryByTestId('email-uniqueness-status')).toBeNull();
    expect(screen.queryByText(/available|already/i)).toBeNull();
    expect(rpc).not.toHaveBeenCalled();
  });

  it('is shown to the person who verified it', async () => {
    invoke.mockResolvedValue({ data: { verified: true, account_exists: true }, error: null });
    render(field());
    await waitFor(() => expect(screen.getByText(EMAIL_ALREADY_IN_USE_MESSAGE)).toBeInTheDocument(), { timeout: 3000 });
  });

  it('is shown once when the form prints the same error under the field', async () => {
    invoke.mockResolvedValue({ data: { verified: true, account_exists: true }, error: null });
    render(<div>{field({ invalid: true, formError: EMAIL_ALREADY_IN_USE_MESSAGE })}<p>{EMAIL_ALREADY_IN_USE_MESSAGE}</p></div>);
    await waitFor(() => expect(invoke).toHaveBeenCalled(), { timeout: 3000 });
    await waitFor(() => expect(screen.getByRole('textbox')).toHaveAttribute('aria-invalid', 'true'));
    expect(screen.getAllByText(EMAIL_ALREADY_IN_USE_MESSAGE)).toHaveLength(1);
    expect(emailStatusRepeatsFormError('taken', 'This field is required')).toBe(false);
  });
});
