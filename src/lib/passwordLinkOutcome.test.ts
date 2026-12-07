import { describe, it, expect } from 'vitest';
import { nextStepForPasswordLink } from './passwordLinkOutcome';

describe('password set from a one-time link', () => {
  it('finishes when the server changed the password', () => {
    expect(nextStepForPasswordLink({ ok: true, password_changed: true })).toEqual({ kind: 'done' });
  });
  it('uses the direct route only for accounts without a profile', () => {
    expect(nextStepForPasswordLink({ ok: false, code: 'profile_not_found' })).toEqual({ kind: 'direct_route' });
  });
  it('never changes the password directly when the server step could not be reached', () => {
    expect(nextStepForPasswordLink(null).kind).toBe('stop');
    expect(nextStepForPasswordLink({ ok: false, code: 'SECOND_FACTOR_CHECK_UNAVAILABLE' }).kind).toBe('stop');
    expect(nextStepForPasswordLink({ ok: false, code: 'profile_unavailable' }).kind).toBe('stop');
  });
  it('shows the server reason when the password is rejected', () => {
    expect(nextStepForPasswordLink({ ok: false, code: 'password_rejected', message: 'Too weak' }))
      .toEqual({ kind: 'stop', message: 'Too weak' });
  });
});
