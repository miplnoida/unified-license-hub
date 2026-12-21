import { describe, it, expect, vi } from 'vitest';
import { resolveInstitutionName, UNNAMED_INSTITUTION } from '@/lib/returns/institutionName';

describe('institution name shown to its own portal users', () => {
  it('uses the name read with the membership without asking again', async () => {
    const load = vi.fn();
    expect(await resolveInstitutionName('Coral Harbour Bank Limited', load)).toBe('Coral Harbour Bank Limited');
    expect(load).not.toHaveBeenCalled();
  });

  it('asks the member-only institution profile when the register name is not readable', async () => {
    expect(await resolveInstitutionName(null, async () => 'Coral Harbour Bank Limited')).toBe('Coral Harbour Bank Limited');
    expect(await resolveInstitutionName('  ', async () => ' Windward Trust Bank Limited ')).toBe('Windward Trust Bank Limited');
  });

  it('falls back to the neutral word only when the profile is refused or empty', async () => {
    expect(await resolveInstitutionName(undefined, async () => { throw new Error('refused'); })).toBe(UNNAMED_INSTITUTION);
    expect(await resolveInstitutionName(undefined, async () => null)).toBe(UNNAMED_INSTITUTION);
  });
});
