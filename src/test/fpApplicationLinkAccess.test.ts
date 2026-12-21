import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

const read = (f: string) => readFileSync(resolve(process.cwd(), 'drizzle/migrations', f), 'utf8');
const body = (sql: string, fn: string) => {
  const start = sql.indexOf(`CREATE OR REPLACE FUNCTION public.${fn}(`);
  return sql.slice(start, sql.indexOf('$function$;', start));
};

describe('An application\'s linked Fit & Proper people are returned only to someone who may read that application', () => {
  const m144 = read('0144_fp_application_linked_person_access.sql');
  const m145 = read('0145_fp_decision_gate_banner_follows_application_links.sql');

  it.each([
    ['application_fp_gate', m144],
    ['check_decision_gates', m145],
  ])('%s refuses a user call that cannot read the application, however it is reached', (fn, sql) => {
    const b = body(sql, fn);
    expect(b).toContain("auth.uid() IS NOT NULL");
    expect(b).toContain("auth.role()");
    expect(b).toMatch(/NOT public\.can_read_application\(v_uid, _application_id\)[\s\S]{0,80}RAISE EXCEPTION 'FORBIDDEN'/);
    // the exemption is never decided by the database role, which is always the owner inside these routines
    expect(b).not.toContain('current_user');
  });

  it('withholds a linked person\'s name unless the caller may read that assessment or person', () => {
    const b = body(m144, 'application_fp_gate');
    expect(b).toContain('public.can_read_fp_assessment(v_uid, a.id)');
    expect(b).toContain("'person', 'Restricted'");
  });

  it('keeps the internal readiness routines out of reach of the browser', () => {
    for (const fn of ['application_fp_readiness', 'post_license_fp_readiness']) {
      expect(m144).toContain(`REVOKE ALL ON FUNCTION public.${fn}(uuid) FROM PUBLIC, anon, authenticated;`);
      expect(m144).not.toMatch(new RegExp(`GRANT EXECUTE ON FUNCTION public\\.${fn}\\(uuid\\) TO [^;]*authenticated`));
    }
  });
});
