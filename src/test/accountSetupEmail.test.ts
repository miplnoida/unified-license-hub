import { describe, expect, it } from 'vitest';
import { accountSetupEmailContent } from '../../supabase/functions/_shared/accountSetupEmail';

const branding: any = { appName: 'Regulatory Portal', logoUrl: '', tagline: '', brandColor: '#1E3A8A', supportEmail: '', supportPhone: '', footerText: '' };
const base = { fullName: 'Asha Rao', username: 'asha@agency.gov', email: 'asha@agency.gov' };

describe('Account set-up email', () => {
  it('renders the set-up link as a clickable button and link in the branded layout', () => {
    const link = 'https://auth.example/verify?token=abc&type=recovery';
    const { html, text } = accountSetupEmailContent(branding, { ...base, link });
    expect(html).toContain('<a href="https://auth.example/verify?token=abc&amp;type=recovery"');
    expect(html).toContain('Set your password');
    expect(html).toContain('Regulatory Portal');
    expect(text).toContain(link);
  });
  it('never contains a password', () => {
    const { html, text } = accountSetupEmailContent(branding, { ...base, link: null });
    expect(html + text).not.toMatch(/temporary password|password:\s/i);
    expect(html).toContain('Forgot password');
  });
});
