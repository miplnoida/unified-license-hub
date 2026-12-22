import { describe, it, expect } from 'vitest';
import { readFileSync, readdirSync } from 'node:fs';
import { resolve } from 'node:path';
const dir = resolve(__dirname, '../../drizzle/migrations');
const sql = (name: string) => { const f = readdirSync(dir).find(f => f.endsWith('.sql') && f.includes(name)); if (!f) throw new Error(name); return readFileSync(resolve(dir, f), 'utf8'); };
describe('merge readiness legacy safeguards', () => {
  it('blocks incomplete working and review facts at approval without revalidating sealed history', () => {
    const s = sql('legacy_aml_fact_sources_require_governed_correction');
    expect(s).toContain("_a.status IN ('draft','returned_for_revision','submitted','reviewed')");
    expect(s).toContain("c->>'key' = 'DATA_QUALITY' AND (c->>'blocking')::boolean");
    expect(s).toContain("'code','FACT_PROVENANCE_INCOMPLETE'");
    expect(s).toContain("'blocking',true,'stage','BOTH'");
    expect(s).not.toMatch(/UPDATE public\.supervisory_assessment/);
  });
  it('retains the shared post-licence approved-application and clearance projection', () => {
    const s = sql('restore_post_license_appointment_projection_after_refresh');
    expect(s).toContain('public.post_license_appointment_approval_internal(v_cs.application_id');
    expect(s).toContain("a.status='approved'");
    expect(s).toContain("'entity.appointment.approval_rechecked'");
    expect(s).not.toContain('EXECUTE d');
  });
});
