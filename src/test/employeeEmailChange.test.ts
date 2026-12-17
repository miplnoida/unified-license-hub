import { describe, expect, it } from 'vitest';
import { emailChangeDecision } from '../../supabase/functions/manage-web-user/emailChange';

const isQa = (e: unknown) => /@qa\.olras\.invalid$/i.test(String(e ?? ''));

describe('Employee sign-in email replacement', () => {
  it('accepts a new valid address and normalises it', () => {
    expect(emailChangeDecision('old@agency.gov', '  New.Name@Agency.gov ', isQa)).toEqual({ ok: true, email: 'new.name@agency.gov' });
  });
  it('refuses an invalid address', () => {
    expect(emailChangeDecision('old@agency.gov', 'not-an-email', isQa)).toMatchObject({ ok: false, code: 'INVALID_EMAIL' });
    expect(emailChangeDecision('old@agency.gov', '', isQa)).toMatchObject({ ok: false, code: 'INVALID_EMAIL' });
  });
  it('refuses the address the account already has', () => {
    expect(emailChangeDecision('old@agency.gov', 'OLD@agency.gov', isQa)).toMatchObject({ ok: false, code: 'UNCHANGED' });
  });
  it('never moves an account between test and real addresses', () => {
    expect(emailChangeDecision('old@agency.gov', 'x@qa.olras.invalid', isQa)).toMatchObject({ ok: false, code: 'QA_BOUNDARY' });
    expect(emailChangeDecision('x@qa.olras.invalid', 'real@agency.gov', isQa)).toMatchObject({ ok: false, code: 'QA_BOUNDARY' });
  });
});
