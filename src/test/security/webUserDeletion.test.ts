import { describe, expect, it } from 'vitest';
import { deleteWebUser, type DeleteDeps } from '../../../supabase/functions/manage-web-user/deleteAccount';

// Monitoring finding "Deleting a web user fails for anyone who has activity history":
// deletion must be recoverable and repeatable, with a failure forced at every stage.

interface World {
  signIn: boolean; profile: boolean; memberships: number; roleGrants: number;
  failAt: string | null; failMessage?: string; refusal?: { code: string; message: string } | null;
  calls: string[];
}
const world = (over: Partial<World> = {}): World => ({
  signIn: true, profile: true, memberships: 1, roleGrants: 1, failAt: null, refusal: null, calls: [], ...over,
});
const boom = (w: World, stage: string) => {
  w.calls.push(stage);
  if (w.failAt === stage) throw new Error(w.failMessage ?? `forced failure at ${stage}`);
};
const deps = (w: World): DeleteDeps => ({
  signInExists: async () => { boom(w, 'lookup'); return w.signIn; },
  preflight: async () => { boom(w, 'preflight'); return w.refusal ?? null; },
  removeSignIn: async () => { boom(w, 'remove_sign_in'); w.signIn = false; w.profile = false; },
  cleanup: [
    { stage: 'revoke_memberships', run: async () => { boom(w, 'revoke_memberships'); w.memberships = 0; } },
    { stage: 'remove_role_grants', run: async () => { boom(w, 'remove_role_grants'); w.roleGrants = 0; } },
  ],
  leftovers: async () => {
    boom(w, 'verify');
    return [w.profile && 'account profile', w.memberships && 'open memberships', w.roleGrants && 'role grants'].filter(Boolean) as string[];
  },
});
const untouched = (w: World) => w.signIn && w.profile && w.memberships === 1 && w.roleGrants === 1;
const gone = (w: World) => !w.signIn && !w.profile && w.memberships === 0 && w.roleGrants === 0;

describe('recoverable, repeatable web-user deletion', () => {
  it('deletes the account and everything linked to it', async () => {
    const w = world();
    const out = await deleteWebUser(deps(w));
    expect(out).toMatchObject({ ok: true, state: 'deleted' });
    expect(gone(w)).toBe(true);
    expect(w.calls).toEqual(['lookup', 'preflight', 'remove_sign_in', 'revoke_memberships', 'remove_role_grants', 'verify']);
  });

  it.each(['lookup', 'preflight', 'remove_sign_in'])('a failure at %s leaves the account fully intact and a repeat completes', async (stage) => {
    const w = world({ failAt: stage });
    const out = await deleteWebUser(deps(w));
    expect(out).toMatchObject({ ok: false, state: 'failed_unchanged', stage, retryable: true });
    expect(untouched(w)).toBe(true);
    expect(w.calls).not.toContain('revoke_memberships');
    w.failAt = null;
    expect(await deleteWebUser(deps(w))).toMatchObject({ ok: true, state: 'deleted' });
    expect(gone(w)).toBe(true);
  });

  it.each(['revoke_memberships', 'remove_role_grants', 'verify'])('a failure at %s is reported as incomplete and a repeat finishes the job', async (stage) => {
    const w = world({ failAt: stage });
    const out = await deleteWebUser(deps(w));
    expect(out).toMatchObject({ ok: false, state: 'incomplete', stage, retryable: true });
    expect(w.signIn).toBe(false);
    expect(w.profile).toBe(false);
    w.failAt = null; w.calls = [];
    const again = await deleteWebUser(deps(w));
    expect(again).toMatchObject({ ok: true, state: 'already_deleted' });
    expect(gone(w)).toBe(true);
    expect(w.calls).not.toContain('remove_sign_in');
    expect(w.calls).not.toContain('preflight');
  });

  it('never reports success while linked records remain', async () => {
    const w = world();
    const d = deps(w);
    d.cleanup = [];
    expect(await deleteWebUser(d)).toMatchObject({ ok: false, state: 'incomplete', stage: 'verify' });
  });

  it('keeps activity history: an account with audit entries is refused unchanged and told to deactivate', async () => {
    const w = world({ failAt: 'remove_sign_in', failMessage: 'ERROR: audit_logs entries are immutable (SQLSTATE P0001)' });
    const out = await deleteWebUser(deps(w));
    expect(out).toMatchObject({ ok: false, state: 'failed_unchanged', code: 'HAS_ACTIVITY_HISTORY', retryable: false });
    expect(untouched(w)).toBe(true);
  });

  it('a refusal before deletion changes nothing (Primary User holder, owned business records)', async () => {
    const w = world({ refusal: { code: 'PRIMARY_USER_HOLDER', message: 'x' } });
    const out = await deleteWebUser(deps(w));
    expect(out).toMatchObject({ ok: false, state: 'refused', code: 'PRIMARY_USER_HOLDER', retryable: false });
    expect(untouched(w)).toBe(true);
    expect(w.calls).toEqual(['lookup', 'preflight']);
  });

  it('repeating a completed deletion is a harmless success', async () => {
    const w = world();
    await deleteWebUser(deps(w));
    w.calls = [];
    expect(await deleteWebUser(deps(w))).toMatchObject({ ok: true, state: 'already_deleted' });
    expect(w.calls).toEqual(['lookup', 'revoke_memberships', 'remove_role_grants', 'verify']);
  });
});
