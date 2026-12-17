import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';

const sql = readFileSync('drizzle/migrations/0122_return_filing_configurable_workflow.sql', 'utf8');
const overrideSql = readFileSync('drizzle/migrations/0123_return_filing_workflow_super_admin_override.sql', 'utf8');

describe('configurable Return Workflow contract', () => {
  it('starts a published pinned workflow when a new return version is submitted', () => {
    expect(sql).toContain('v_instance_id := public.returns_start_filing_workflow(v.filing_id, _version_id);');
    expect(sql).toContain("'return_filing', _filing_id");
    expect(sql).toContain('v_version_row.snapshot');
  });

  it('allows only the final workflow level to accept the filing', () => {
    expect(sql).toContain("IF v_mapped_action = 'approve' THEN");
    expect(sql).toContain("IF COALESCE((v_ctx->>'is_last')::boolean, false) THEN");
    expect(sql).toContain("WHEN v_mapped_action = 'approve' THEN 'RETURN_WORKFLOW_STEP_APPROVED'");
  });

  it('restarts a corrected return at Level 1 under the same pinned workflow', () => {
    expect(sql).toContain("IF v_existing.id IS NOT NULL AND v_existing.status = 'paused' THEN");
    expect(sql).toContain('ORDER BY COALESCE((s.value->>\'step_order\')::int, 0) ASC LIMIT 1;');
    expect(sql).toContain("status = 'active', completed_at = NULL, paused_at = NULL,");
  });

  it('keeps the previous review path only for filings without a workflow instance', () => {
    expect(sql).toContain('Historical fixed path for filings with no configurable workflow instance.');
    expect(sql).toContain("'review_path', 'LEGACY_NO_WORKFLOW_INSTANCE'");
    expect(sql).not.toContain('INSERT INTO public.workflow_instances SELECT');
  });

  it('uses the same Super Admin override as the existing workflow engine', () => {
    expect(overrideSql).toContain("IF NOT v_role_match AND 'super_admin' = ANY(v_actor_system_roles) THEN");
  });
});
