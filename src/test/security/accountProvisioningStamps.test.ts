import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

const read = (p: string) => readFileSync(resolve(process.cwd(), p), 'utf8');

// DEF-E4-20: the sign-up routine gives every new account the public default, so the
// account-creating function must stamp the trusted account type and role itself,
// after the account exists, and only with values it controls.
describe('trusted account labels are stamped by the provisioning function (DEF-E4-20)', () => {
  it('create-web-user stamps an allowed account type after creating the account', () => {
    const src = read('supabase/functions/create-web-user/index.ts');
    const created = src.indexOf('auth.admin.createUser');
    const stamp = src.indexOf('updates.user_type');
    expect(created).toBeGreaterThan(-1);
    expect(stamp).toBeGreaterThan(created);
    expect(src).toMatch(/\['primary', 'secondary', 'employee'\]\.includes\(String\(user_type\)\)/);
  });

  it('create-web-user marks the account as server-provisioned', () => {
    expect(read('supabase/functions/create-web-user/index.ts')).toContain('olras_provisioned: true');
  });
});

// Owner decision 2026-12-14: licence issue never creates or converts a portal user.
// Portal users are created only by staff from the admin panel (create-web-user).
describe('licence issue never creates or converts a portal user', () => {
  const issue = read('supabase/functions/approve-pre-licensee/index.ts');
  const code = issue.replace(/\/\*[\s\S]*?\*\//g, '').replace(/^\s*\/\/.*$/gm, '');

  it('creates no account and no sign-in link', () => {
    for (const forbidden of ['auth.admin', 'createUser', 'generateLink', 'olras_provisioned', 'generatePassword']) {
      expect(code).not.toContain(forbidden);
    }
  });

  it('never reads or writes accounts, roles or portal defaults', () => {
    for (const forbidden of ['"profiles"', '"user_roles"', '"pre_license_users"', 'seed_external_portal_defaults', 'licensee_primary', 'entity_user_access', 'entity_user_memberships']) {
      expect(code).not.toContain(forbidden);
    }
  });

  it('answers no account detail, password or setup link', () => {
    for (const forbidden of ['web_user_email', 'password_setup_url', 'web_user_password']) {
      expect(code).not.toContain(forbidden);
    }
    expect(code).toContain('web_user_created: false');
    expect(code).toContain('primary_user_required: primaryUserRequired');
  });

  it('decides "missing Primary User" only through the server routine', () => {
    expect(code).toContain('"entity_primary_user_status_internal"');
    expect(code).not.toContain('user_type');
  });

  it('raises the staff notice once per licence, and never on the renewal branch', () => {
    expect(code).toMatch(/_idempotency_suffix: license\.id/);
    const renewalStart = code.indexOf('if (isRenewal) {');
    const newLicenceStart = code.indexOf('.eq("application_id", application_id)');
    expect(renewalStart).toBeGreaterThan(-1);
    expect(newLicenceStart).toBeGreaterThan(renewalStart);
    expect(code.slice(renewalStart, newLicenceStart)).not.toContain('notification_enqueue_event');
    expect(code.slice(renewalStart, newLicenceStart)).not.toContain('entity_primary_user_status');
    expect(code.slice(newLicenceStart)).toContain('notification_enqueue_event');
  });

  it('the approval step forwards no account detail to the screen', () => {
    const src = read('supabase/functions/perform-workflow-action/index.ts');
    expect(src).toMatch(/\["web_user_password", "web_user_email", "password_setup_url"\]/);
  });

  it('a signed-in caller can never raise the notice', () => {
    const src = read('supabase/functions/dispatch-notification-event/index.ts');
    const set = src.match(/TRUSTED_SERVER_ONLY_EVENTS = new Set<string>\(\[([\s\S]*?)\]\)/);
    expect(set?.[1]).toContain('"license.primary_user_required"');
    expect(src).toMatch(/!__workerGate\.ok && TRUSTED_SERVER_ONLY_EVENTS\.has/);
  });

  it('only the overdue job can raise a step escalation notice', () => {
    const src = read('supabase/functions/dispatch-notification-event/index.ts');
    const set = src.match(/TRUSTED_SERVER_ONLY_EVENTS = new Set<string>\(\[([\s\S]*?)\]\)/);
    expect(set?.[1]).toContain('"workflow.step_escalation"');
  });
});
