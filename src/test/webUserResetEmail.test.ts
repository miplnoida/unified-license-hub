import { describe, expect, it } from 'vitest';
import { passwordResetEmailContent, passwordResetEmailRequest, resetEmailAccepted } from '../../supabase/functions/toggle-user-status/resetEmail';

const branding: any = { appName: 'Regulatory Portal', logoUrl: '', tagline: '', brandColor: '#1E3A8A', supportEmail: '', supportPhone: '', footerText: '' };

describe('Web-user reset email', () => {
  it('enters the email sender direct-send branch and preserves the authenticated actor for QA safeguards', async () => {
    const content = passwordResetEmailContent(branding, 'Asha Rao', 'asha@agency.gov', 'https://auth.example/verify');
    const body = JSON.parse(JSON.stringify(passwordResetEmailRequest('asha@agency.gov', 'authorized-actor', content)));
    // The receiver checks these exact fields before it can call a provider.
    const accepted = await resetEmailAccepted(async () => {
      if (!(body.type === 'email' && body.to && body.subject)) return new Response(JSON.stringify({ success: false }));
      expect(body.to).toBe('asha@agency.gov');
      expect(body.actor_user_id).toBe('authorized-actor');
      expect(body.body).toBe(content.text);
      expect(body.html).toBe(content.html);
      expect(body).not.toHaveProperty('to_email');
      return new Response(JSON.stringify({ success: true }));
    });
    expect(accepted).toBe(true);
  });
  it('uses the existing branded layout with a clickable button and unchanged one-time link', () => {
    const link = 'https://auth.example/verify?token=reserved&type=recovery&redirect_to=https%3A%2F%2Fportal.example%2Freset-password';
    const { html, text } = passwordResetEmailContent(branding, 'Asha Rao', 'asha@agency.gov', link);
    const document = new DOMParser().parseFromString(html, 'text/html');
    const anchors = [...document.querySelectorAll('a')].filter(a => a.href === link);
    expect(anchors.length).toBeGreaterThanOrEqual(2);
    expect(anchors.some(a => a.textContent?.trim() === 'Set your password')).toBe(true);
    expect(html).toContain('Regulatory Portal');
    expect(text).toContain(link);
    expect(text).toContain('newest reset email');
    expect(text).toContain('sign in with your email and new password');
    expect(html + text).not.toMatch(/temporary password|password:\s/i);
  });
  it('escapes account details in HTML', () => {
    const { html } = passwordResetEmailContent(branding, '<script>alert(1)</script>', 'asha@agency.gov', 'https://auth.example/verify');
    expect(html).not.toContain('<script>');
    expect(html).toContain('&lt;script&gt;');
  });
  it('reports provider acceptance only for a successful response', async () => {
    expect(await resetEmailAccepted(async () => new Response(JSON.stringify({ success: true })))).toBe(true);
  });
  it.each([{ success: false }, { success: false, skipped: 'qa_origin' }, {}])('does not claim sending for HTTP 200 with %j', async result => {
    expect(await resetEmailAccepted(async () => new Response(JSON.stringify(result)))).toBe(false);
  });
  it('refuses transport errors, non-200 errors and invalid responses', async () => {
    expect(await resetEmailAccepted(async () => { throw new Error('offline'); })).toBe(false);
    expect(await resetEmailAccepted(async () => new Response(JSON.stringify({ success: true }), { status: 500 }))).toBe(false);
    expect(await resetEmailAccepted(async () => new Response('invalid'))).toBe(false);
  });
});