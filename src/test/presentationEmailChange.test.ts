import { describe, expect, it } from 'vitest';
import { emailChangeDecision, type PresentationEmailAuthority } from '../../supabase/functions/manage-web-user/emailChange';
import { isQaEmail, resolveEmailOrigin, originHoldCode } from '../../supabase/functions/_shared/qa-suppression';

const oldEmail = 'aisha.greenaway-cole@qa.olras.invalid';
const newEmail = 'aisha.greenaway-cole@yopmail.com';
const authority: PresentationEmailAuthority = {
  userId: 'c4a8a2ff-e2d2-4b69-acde-9ba20be331ec',
  licenseeId: '5aad857e-894a-4aa2-890b-0796bb963e5a',
  registeredQa: true, superAdmin: true,
};
describe('Owner-approved presentation email replacement', () => {
  it('accepts the approved existing account and destination', () => {
    expect(emailChangeDecision(oldEmail, newEmail, isQaEmail, authority)).toEqual({ ok: true, email: newEmail });
  });
  it('supports rollback on the same account', () => {
    expect(emailChangeDecision(newEmail, oldEmail, isQaEmail, authority)).toEqual({ ok: true, email: oldEmail });
  });
  it.each([
    { ...authority, userId: 'another-user' },
    { ...authority, licenseeId: 'another-institution' },
    { ...authority, registeredQa: false },
    { ...authority, superAdmin: false },
    undefined,
  ])('refuses the exception without every trusted prerequisite: %j', (context) => {
    expect(emailChangeDecision(oldEmail, newEmail, isQaEmail, context)).toMatchObject({ ok: false, code: 'QA_BOUNDARY' });
  });
  it('does not allow another destination or classify the domain as QA', () => {
    expect(emailChangeDecision(oldEmail, 'other@yopmail.com', isQaEmail, authority)).toMatchObject({ ok: false, code: 'QA_BOUNDARY' });
    expect(isQaEmail(newEmail)).toBe(false);
  });
  it('does not allow a different original address', () => {
    expect(emailChangeDecision('other@qa.olras.invalid', newEmail, isQaEmail, authority)).toMatchObject({ ok: false, code: 'QA_BOUNDARY' });
  });
  it('withholds address-only external notices using the updated registry', async () => {
    const admin = { from(table: string) {
      const query: any = {
        select() { return query; },
        in(column: string, values: string[]) {
          query.rows = table === 'qa_identity_registry' && column === 'matched_email' && values.includes(newEmail)
            ? [{ user_id: authority.userId }] : [];
          return query;
        },
        limit() { return query; },
        then(resolve: any) { return Promise.resolve({ data: query.rows ?? [], error: null }).then(resolve); },
      };
      return query;
    } };
    const origin = await resolveEmailOrigin(admin, { to: newEmail });
    expect(origin).toEqual({ origin: 'qa', reason: 'qa_recipient_identity' });
    expect(originHoldCode(origin)).toBe('qa_suppressed');
  });
});