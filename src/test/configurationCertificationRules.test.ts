import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { toConfigWriteError } from '@/lib/configWriter';
const sql = (n: string) => readFileSync(resolve(__dirname, '../../drizzle/migrations/' + n), 'utf8');
describe('configuration certification rules', () => {
  const integrity = sql('0140_configuration_server_integrity_rules.sql');
  it('rejects blank workflow, step and fee names server-side', () => {
    for (const t of ['approval_workflows', 'approval_steps', 'fee_configurations']) {
      expect(integrity).toMatch(new RegExp(`ALTER TABLE public\\.${t}[\\s\\S]*?CHECK \\(btrim\\(name\\) <> ''\\)`));
    }
  });
  it('rejects negative fees and duplicate active fees in the exact scope', () => {
    expect(integrity).toContain('CHECK (amount >= 0)');
    const index = integrity.split('CREATE UNIQUE INDEX')[1];
    for (const k of ['regulator_id', 'sector_id', 'sub_sector_id', 'category_id', 'service_id', 'form_id', 'fee_type']) expect(index).toContain(k);
    expect(index).toContain('WHERE is_active');
  });
  it('explains invalid values without showing a constraint name', () => {
    const error = toConfigWriteError({ code: '23514', message: 'violates check constraint x' }, 'fee configuration');
    expect(error.message).toBe('This fee configuration has a missing or invalid value. Check the name and amounts and try again.');
  });
  it('counts SLA hours inside the calendar hours, in its timezone, excluding holidays', () => {
    const body = sql('0141_sla_duration_respects_calendar_working_hours.sql');
    expect(body).toContain('AT TIME ZONE cal.timezone');
    expect(body).toContain('cal.working_start_time');
    expect(body).toContain('cal.working_end_time');
    expect(body).toContain('h.holiday_date = local_day');
    expect(body).toContain('remaining := remaining - available');
    expect(body).not.toContain('v_remaining <= 24');
    expect(body).not.toMatch(/UPDATE public\./);
  });
  it('permits zero for terminal steps only, keeping unset defaults possible', () => {
    expect(sql('0142_workflow_nonterminal_step_requires_positive_sla.sql')).toContain('CHECK (is_terminal OR sla_hours IS NULL OR sla_hours > 0)');
  });
  it('answers malformed registration requests plainly without reaching registration creation', () => {
    const src = readFileSync(resolve(__dirname, '../../supabase/functions/register-pre-licensee/index.ts'), 'utf8');
    const guard = src.indexOf('code: "INVALID_REQUEST"');
    expect(guard).toBeGreaterThan(-1);
    expect(guard).toBeLessThan(src.indexOf('auth.admin.createUser'));
    expect(src.slice(0, guard)).toContain('Array.isArray(parsed)');
  });
});
