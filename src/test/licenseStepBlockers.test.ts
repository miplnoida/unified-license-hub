import { describe, expect, it } from 'vitest';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { effectiveStepBlockers } from '@/lib/licenseStepBlockers';

const LEGAL = { key: 'LEGAL_BASIS', label: 'Legal basis must be recorded for this decision' };
const NOTICE = { key: 'NOTICE_NOT_ISSUED', label: 'Notice of proposed action has not been issued' };

describe('licence step blockers', () => {
  it('keeps the legal-basis blocker while the Legal basis box is empty', () => {
    expect(effectiveStepBlockers([LEGAL], [{ key: 'legal_basis' }], { legal_basis: '  ' })).toEqual([LEGAL]);
  });
  it('clears the legal-basis blocker once the officer enters the legal basis on that step', () => {
    expect(effectiveStepBlockers([LEGAL], [{ key: 'legal_basis' }], { legal_basis: 'Act, section 24' })).toEqual([]);
  });
  it('never clears it for a step that has no Legal basis box', () => {
    expect(effectiveStepBlockers([LEGAL], [{ key: 'effective_date' }], { legal_basis: 'Act, section 24' })).toEqual([LEGAL]);
  });
  it('never clears any other blocker', () => {
    expect(effectiveStepBlockers([LEGAL, NOTICE], [{ key: 'legal_basis' }], { legal_basis: 'Act, section 24' })).toEqual([NOTICE]);
  });
  it('records the legal basis on the open review only where none is recorded, after the authority check', () => {
    const dir = join(process.cwd(), 'drizzle/migrations');
    const file = readdirSync(dir).find((f) => f.endsWith('licence_decision_records_legal_basis_given_at_decision.sql'));
    expect(file).toBeTruthy();
    const sql = readFileSync(join(dir, file as string), 'utf8');
    const authority = sql.indexOf('license_lifecycle_action_require_authority(_action_key)');
    const record = sql.indexOf('SET legal_basis = v_legal');
    const judged = sql.indexOf('v_avail := public.license_lifecycle_available_actions(_license_id)');
    expect(authority).toBeGreaterThan(0);
    expect(record).toBeGreaterThan(authority);
    expect(judged).toBeGreaterThan(record);
    expect(sql).toMatch(/btrim\(COALESCE\(m\.legal_basis, ''\)\) = ''/);
    expect(sql).toMatch(/m\.status = 'open'/);
  });
});
