import { describe, expect, it } from 'vitest';
import {
  buildDeclarationEmail, invitationSendDecision, isRawToken, portalBase,
} from '../../../supabase/functions/fp-declaration-notify/decision';

// Owner rule (DS-1): no signed-in user can choose who receives an email or what it says.
// The recipient and wording come from the stored invitation; each invitation is emailed once.
const now = new Date('2026-12-03T10:00:00Z');
const open = {
  id: 'inv-1', token_hash: 'h', status: 'PENDING', expires_at: '2026-12-10T10:00:00Z',
  submitted_at: null, sent_at: null, recipient_email: 'officer.named@institution.example',
};

describe('declaration invitation email', () => {
  it('sends to the address stored with the invitation', () => {
    expect(invitationSendDecision({ invitation: open, callerCanRead: true, individualEmail: 'other@x.example', now }))
      .toEqual({ ok: true, recipient: 'officer.named@institution.example' });
  });
  it("falls back to the individual's address on file", () => {
    expect(invitationSendDecision({ invitation: { ...open, recipient_email: null }, callerCanRead: true, individualEmail: 'onfile@x.example', now }))
      .toEqual({ ok: true, recipient: 'onfile@x.example' });
  });
  it('refuses a caller who cannot read the invitation, and an unknown invitation, identically', () => {
    const refused = { ok: false, status: 403, code: 'invitation_not_authorised' };
    expect(invitationSendDecision({ invitation: open, callerCanRead: false, individualEmail: null, now })).toEqual(refused);
    expect(invitationSendDecision({ invitation: null, callerCanRead: true, individualEmail: null, now })).toEqual(refused);
  });
  it('refuses a second send of the same invitation', () => {
    expect(invitationSendDecision({ invitation: { ...open, sent_at: '2026-12-03T09:00:00Z' }, callerCanRead: true, individualEmail: null, now }))
      .toEqual({ ok: false, status: 409, code: 'already_sent' });
  });
  it('refuses submitted, expired and superseded invitations', () => {
    const code = (inv: typeof open) => (invitationSendDecision({ invitation: inv, callerCanRead: true, individualEmail: null, now }) as { code: string }).code;
    expect(code({ ...open, submitted_at: '2026-12-02T00:00:00Z' } as never)).toBe('declaration_already_submitted');
    expect(code({ ...open, expires_at: '2026-12-03T10:00:00Z' })).toBe('invitation_expired');
    expect(code({ ...open, status: 'EXPIRED' })).toBe('invitation_not_open');
  });
  it('refuses when no usable address is on file', () => {
    expect(invitationSendDecision({ invitation: { ...open, recipient_email: 'a@b.example, c@d.example' }, callerCanRead: true, individualEmail: null, now }))
      .toEqual({ ok: false, status: 422, code: 'no_recipient_on_file' });
    expect(invitationSendDecision({ invitation: { ...open, recipient_email: null }, callerCanRead: true, individualEmail: '', now }))
      .toEqual({ ok: false, status: 422, code: 'no_recipient_on_file' });
  });
  it('escapes stored names so they cannot inject markup or links', () => {
    const mail = buildDeclarationEmail({ kind: 'invite', individualName: '<a href="https://evil.example">x</a>', entityName: '<script>1</script>', link: 'https://portal.example/declaration/abc' });
    expect(mail.html).not.toContain('<script>');
    expect(mail.html).not.toContain('<a href="https://evil.example">');
    expect(mail.html).toContain('https://portal.example/declaration/abc');
    expect(mail.subject).toBe('Fit & Proper Declaration — Action Required');
  });
  it('uses reminder wording for a reminder', () => {
    const mail = buildDeclarationEmail({ kind: 'reminder', individualName: 'Marcia Joseph', entityName: null, link: 'https://p.example/declaration/t' });
    expect(mail.subject).toMatch(/^Reminder:/);
    expect(mail.text).toContain('is still outstanding.');
  });
  it('builds the link only from the configured address or an allow-listed page', () => {
    expect(portalBase('https://portal.example/', 'https://evil.example', false)).toBe('https://portal.example');
    expect(portalBase('', 'https://app.example', true)).toBe('https://app.example');
    expect(portalBase('', 'https://evil.example', false)).toBeNull();
    expect(portalBase('', null, false)).toBeNull();
    expect(portalBase('javascript:alert(1)', null, false)).toBeNull();
  });
  it('accepts only well-formed link tokens', () => {
    expect(isRawToken('a'.repeat(64))).toBe(true);
    expect(isRawToken('3f2c9a1e-7b44-4c1d-9a55-0e8d6b2f1c77')).toBe(true);
    expect(isRawToken('short')).toBe(false);
    expect(isRawToken('a'.repeat(40) + '/../x')).toBe(false);
  });
});
