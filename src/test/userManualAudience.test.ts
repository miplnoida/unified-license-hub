import { describe, it, expect } from 'vitest';
import { visibleTo, staffOnly } from '../../supabase/functions/user-manual/audience';
import { PROCESS_SECTIONS } from '../../supabase/functions/user-manual/content/sections';
import { PERSONAS } from '../../supabase/functions/user-manual/content/personas';
import * as appManual from '@/content/user-manual';

describe('user manual: staff-only chapters are decided by the server', () => {
  it('never returns a staff-only entry to an external account', () => {
    expect(PROCESS_SECTIONS.some((s) => s.audience === 'internal')).toBe(true);
    expect(visibleTo(PROCESS_SECTIONS, false).some((s) => s.audience === 'internal')).toBe(false);
    expect(visibleTo(PERSONAS, false).some((p) => p.audience === 'internal')).toBe(false);
  });

  it('returns every entry to staff', () => {
    expect(visibleTo(PROCESS_SECTIONS, true)).toHaveLength(PROCESS_SECTIONS.length);
  });

  it('withholds whole staff-only chapters from external accounts', () => {
    expect(staffOnly(['a', 'b'], [], false)).toEqual([]);
    expect(staffOnly(['a', 'b'], [], true)).toEqual(['a', 'b']);
  });

  it('ships no manual chapter with the app itself', () => {
    const exported = Object.keys(appManual);
    for (const name of ['PERSONAS', 'PROCESS_SECTIONS', 'NARRATIVE_SECTIONS', 'ENTITY_360_SECTIONS', 'AI_SURFACES', 'JOURNEYS', 'DEMO_SCRIPTS', 'AI_DEMO_SCENARIOS']) {
      expect(exported).not.toContain(name);
    }
  });
});
