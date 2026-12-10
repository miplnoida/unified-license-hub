import { describe, expect, it, vi, beforeEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';

const invoke = vi.fn();
vi.mock('@/integrations/supabase/client', () => ({ supabase: { functions: { invoke: (...a: any[]) => invoke(...a) } } }));
vi.mock('sonner', () => ({ toast: { error: vi.fn(), success: vi.fn(), info: vi.fn() } }));

import { EmailVerificationSection } from '@/components/registration/EmailVerificationSection';

describe('email verification code stage', () => {
  beforeEach(() => invoke.mockReset());

  it('reports a refused code as rejected, and as entered again once it is edited', async () => {
    invoke.mockImplementation(async (name: string) => name === 'send-registration-otp'
      ? { data: { ok: true }, error: null }
      : { data: { error: 'Invalid verification code' }, error: null });
    const stages: Array<string | undefined> = [];
    render(
      <EmailVerificationSection
        form={{ email: 'officer@example.org', emailVerified: false } as any}
        errors={{}}
        setField={() => {}}
        onCodeSentChange={(_sent, stage) => stages.push(stage)}
      />,
    );
    fireEvent.click(screen.getByRole('button', { name: 'Send Verification Code' }));
    const box = await screen.findByLabelText('Verification code');
    expect(stages.at(-1)).toBe('sent');

    fireEvent.change(box, { target: { value: '111111' } });
    expect(stages.at(-1)).toBe('entered');

    fireEvent.click(screen.getByRole('button', { name: 'Verify' }));
    await waitFor(() => expect(stages.at(-1)).toBe('rejected'));
    expect(screen.getByRole('alert')).toHaveTextContent('Invalid verification code');

    fireEvent.change(box, { target: { value: '222222' } });
    expect(stages.at(-1)).toBe('entered');
    expect(screen.queryByRole('alert')).toBeNull();
  });
});
