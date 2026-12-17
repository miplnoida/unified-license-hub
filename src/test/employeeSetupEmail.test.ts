import { describe, expect, it, vi } from 'vitest';
import { requestSetupEmail } from '../../supabase/functions/create-web-user/setupEmail';

describe('Employee account setup email outcome', () => {
  it('requests the email and reports provider acceptance without claiming delivery', async () => {
    const send = vi.fn().mockResolvedValue({ data: { success: true }, error: null });
    expect(await requestSetupEmail(true, send)).toEqual({ status: 'accepted' });
    expect(send).toHaveBeenCalledOnce();
  });
  it('does not silently treat HTTP 200 delivery failures as success', async () => {
    expect(await requestSetupEmail(true, async () => ({ data: { success: false }, error: null })))
      .toEqual({ status: 'not_sent', code: 'SEND_FAILED' });
  });
  it('keeps QA withholding visible without overriding the hold', async () => {
    expect(await requestSetupEmail(true, async () => ({ data: { success: false, skipped: 'qa_origin' }, error: null })))
      .toEqual({ status: 'not_sent', code: 'EMAIL_WITHHELD' });
  });
  it('reports transport failures without breaking account creation', async () => {
    expect(await requestSetupEmail(true, async () => ({ data: null, error: new Error('failed') })))
      .toEqual({ status: 'not_sent', code: 'SEND_FAILED' });
    expect(await requestSetupEmail(true, async () => { throw new Error('failed'); }))
      .toEqual({ status: 'not_sent', code: 'SEND_FAILED' });
  });
  it('does not send for an unrequested non-employee email', async () => {
    const send = vi.fn();
    expect(await requestSetupEmail(false, send)).toEqual({ status: 'not_requested' });
    expect(send).not.toHaveBeenCalled();
  });
});