import { describe, expect, it } from 'vitest';
import { keepsStaffPassword, unknowablePassword } from '../../supabase/functions/_shared/startingPassword';

describe('starting password of an account created by staff', () => {
  it('is never the one staff typed for a real address', () => {
    for (const email of ['person@company.com', 'qa-e4-x@company.com', 'qa.olras.invalid@company.com', '', null]) expect(keepsStaffPassword(email)).toBe(false);
  });
  it('is kept only for an address that can never receive a link', () => {
    expect(keepsStaffPassword('qa-e4-new@qa.olras.invalid')).toBe(true);
  });
  it('is different every time when nobody may know it', () => {
    expect(unknowablePassword()).not.toBe(unknowablePassword());
    expect(unknowablePassword().length).toBeGreaterThanOrEqual(64);
  });
});
