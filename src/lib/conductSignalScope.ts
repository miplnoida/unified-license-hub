/**
 * Scope of a new supervisory signal (DEF-E3-67).
 *
 * The server refuses a signal that names neither an institution nor a sector for
 * everyone except a Super Administrator, so the form must collect one of them.
 * The server remains the authority; this only shapes the request.
 */
export interface SignalScopeInput {
  institutionId?: string | null;
  sectorId?: string | null;
  /** Sectors known to the form, used to resolve the regulator of the chosen sector. */
  sectors?: { id: string; regulator_id?: string | null }[];
}

export interface SignalScopePayload {
  licensee_id?: string;
  sector_id?: string;
  regulator_id?: string;
}

const clean = (v?: string | null) => (v && v !== 'none' ? v : null);

/** True when the signal names an institution or a sector. */
export function hasSignalScope(i: SignalScopeInput): boolean {
  return Boolean(clean(i.institutionId) || clean(i.sectorId));
}

/** Only the scope keys that were actually chosen; never an empty string. */
export function buildSignalScopePayload(i: SignalScopeInput): SignalScopePayload {
  const out: SignalScopePayload = {};
  const institution = clean(i.institutionId);
  const sector = clean(i.sectorId);
  if (institution) out.licensee_id = institution;
  if (sector) {
    out.sector_id = sector;
    const regulator = i.sectors?.find((s) => s.id === sector)?.regulator_id;
    if (regulator) out.regulator_id = regulator;
  }
  return out;
}
