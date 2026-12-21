import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

// Contract regression for DEF-E3-92: a licence issued from an application must
// record its institution as holder, otherwise the institution's Primary User is
// refused every renewal and post-licence request.
const sql = readFileSync(resolve(__dirname,
  '../../drizzle/migrations/0139_licence_holder_is_the_institution.sql'), 'utf8');
const body = sql.split('AS $function$')[1].split('$function$')[0];

describe('licence holder at issuance', () => {
  it('records the linked institution as the holder when the licence is issued', () => {
    expect(body).toContain('SET holder_id = NEW.entity_id');
    expect(body).toContain('WHERE l.id = NEW.license_id');
    expect(sql).toMatch(/AFTER INSERT ON public\.entity_licenses\s+FOR EACH ROW/);
  });

  it('acts only on the issuance link, never on seeded or manually attached licences', () => {
    const guard = body.split('UPDATE public.licenses')[0];
    expect(guard).toContain("NEW.source IS DISTINCT FROM 'LICENCE_ISSUANCE'");
    expect(guard).toContain('RETURN NEW');
  });

  it('never moves a licence that an institution already holds', () => {
    expect(body).toContain('NOT EXISTS (SELECT 1 FROM public.licensees h WHERE h.id = l.holder_id)');
  });

  it('replaces only the applicant of the originating application', () => {
    expect(body).toMatch(/a\.id = l\.application_id AND a\.applicant_id = l\.holder_id/);
  });

  it('cannot be called directly by signed-in or anonymous users', () => {
    expect(sql).toMatch(/REVOKE ALL ON FUNCTION public\.tg_entity_licenses_holder_is_institution\(\) FROM PUBLIC, anon, authenticated/);
  });
});
