import { describe, expect, it, vi, beforeEach } from 'vitest';
import { render, screen, waitFor } from '@testing-library/react';
import {
  EMAIL_ALREADY_IN_USE_MESSAGE,
  EMAIL_UNIQUENESS_CHECKING_MESSAGE,
  emailStatusRepeatsFormError,
} from '@/lib/emailFieldConfig';

const rpc = vi.fn();
vi.mock('@/integrations/supabase/client', () => ({
  supabase: { rpc: (...a: unknown[]) => rpc(...a), functions: { invoke: vi.fn() } },
}));

import { EmailFieldControl } from '@/components/forms/EmailFieldControl';

const settings = { requireVerification: false, requireUniqueness: true };

describe('email already in use is shown once', () => {
  beforeEach(() => { rpc.mockReset(); rpc.mockResolvedValue({ data: true, error: null }); });

  it('knows when the form error already says it', () => {
    expect(emailStatusRepeatsFormError('taken', EMAIL_ALREADY_IN_USE_MESSAGE)).toBe(true);
    expect(emailStatusRepeatsFormError('taken', 'This email is already registered')).toBe(true);
    expect(emailStatusRepeatsFormError('checking', EMAIL_UNIQUENESS_CHECKING_MESSAGE)).toBe(true);
    expect(emailStatusRepeatsFormError('taken', 'This field is required')).toBe(false);
    expect(emailStatusRepeatsFormError('taken', null)).toBe(false);
    expect(emailStatusRepeatsFormError('available', EMAIL_ALREADY_IN_USE_MESSAGE)).toBe(false);
  });

  it('shows the message itself while the form has no error', async () => {
    render(<EmailFieldControl fieldKey="email" value="taken@example.com" onChange={() => {}} settings={settings} />);
    await waitFor(() => expect(screen.getByText(EMAIL_ALREADY_IN_USE_MESSAGE)).toBeInTheDocument(), { timeout: 3000 });
  });

  it('stays silent once the form prints the same error under the field', async () => {
    render(
      <div>
        <EmailFieldControl fieldKey="email" value="taken@example.com" onChange={() => {}} settings={settings} invalid formError={EMAIL_ALREADY_IN_USE_MESSAGE} />
        <p>{EMAIL_ALREADY_IN_USE_MESSAGE}</p>
      </div>,
    );
    await waitFor(() => expect(rpc).toHaveBeenCalled(), { timeout: 3000 });
    await waitFor(() => expect(screen.getByRole('textbox')).toHaveAttribute('aria-invalid', 'true'));
    expect(screen.getAllByText(EMAIL_ALREADY_IN_USE_MESSAGE)).toHaveLength(1);
  });
});
