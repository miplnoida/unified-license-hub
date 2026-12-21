import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

// Contract regression for DEF-E3-90: an approved renewal must be able to update
// the licence, acting as the verified approver and never skipping authority.
// The live journey is recorded in the functional tracker.
const sql = readFileSync(resolve(__dirname,
  '../../.lovable/reviews/licensing/0137_governed_approval_acts_as_approver.sql'), 'utf8');
const body = sql.split('AS $function$')[1];

describe('licence step inside the governed final approval', () => {
  it('lends the approver identity only on the server connection, in the trusted decision context', () => {
    const guard = body.split('PERFORM set_config(')[0];
    expect(guard).toContain('auth.uid() IS NULL');
    expect(guard).toContain("current_setting('app.workflow_mutation_context', true), '') = 'trusted'");
    expect(guard).toContain("= 'service_role'");
    expect(guard).toContain('v_governed_actor := public.workflow_effect_actor()');
  });

  it('still refuses a caller with no identity and still checks licence authority afterwards', () => {
    const afterGuard = body.split("PERFORM set_config('request.jwt.claim.sub', v_governed_actor::text, true);")[1];
    const refusal = afterGuard.indexOf("IF auth.uid() IS NULL THEN RAISE EXCEPTION 'FORBIDDEN'");
    const authority = afterGuard.indexOf('PERFORM public.license_lifecycle_action_require_authority(_action_key)');
    const action = afterGuard.indexOf('public.license_lifecycle_action(_license_id');
    expect(refusal).toBeGreaterThan(-1);
    expect(authority).toBeGreaterThan(refusal);
    expect(action).toBeGreaterThan(authority);
  });

  it('keeps the blocking fee and verification gate before a renewal is granted', () => {
    expect(body).toMatch(/_action_key IN \('APPROVE_RENEWAL'[^)]*\) THEN\s+v_gates := public\.license_lifecycle_gates/);
    expect(body).toContain("RAISE EXCEPTION 'BLOCKED'");
  });

  it('takes the approver identity back once the step has run', () => {
    const tail = body.split('v_result := public.license_lifecycle_action(')[1];
    expect(tail).toContain("PERFORM set_config('request.jwt.claim.sub', '', true);");
    expect(tail.indexOf("set_config('request.jwt.claim.sub', '', true)")).toBeLessThan(tail.indexOf('RETURN v_result'));
  });
});

describe('final approval of a post-licence request', () => {
  const edge = readFileSync(resolve(__dirname,
    '../../supabase/functions/perform-workflow-action/index.ts'), 'utf8');

  it('never runs or queues initial-licence issue for a renewal or other post-licence decision', () => {
    const guard = edge.indexOf('if (finalResult.post_license === true) {');
    const issue = edge.indexOf('/functions/v1/approve-pre-licensee');
    const queue = edge.indexOf('"licensing_provisioning_enqueue"');
    expect(guard).toBeGreaterThan(-1);
    expect(guard).toBeLessThan(issue);
    expect(guard).toBeLessThan(queue);
    const block = edge.slice(guard, issue);
    expect(block).toContain('return jsonResponse(req, 200');
    expect(block).not.toContain('provisioning_warning');
  });
});

describe('background licence set-up queue', () => {
  const queueSql = readFileSync(resolve(__dirname,
    '../../.lovable/reviews/licensing/0138_provisioning_queue_initial_licence_only.sql'), 'utf8');

  it('is filled only when an initial licence application is approved', () => {
    expect(queueSql).toMatch(/NEW\.status = 'approved' AND \(OLD\.status IS DISTINCT FROM NEW\.status\)\s+AND public\.application_is_initial_licence\(NEW\.id\) THEN\s+PERFORM public\.licensing_provisioning_enqueue\(NEW\.id\)/);
  });
});
