// All-regulators rule for the Web Users listing: an institution's accounts are listed only to a
// Super Administrator or an officer assigned to every regulator of that institution.
// Pure helpers shared by the function and its test.

export interface ListedProfile {
  licensee_id?: string | null;
  [key: string]: unknown;
}

/** Distinct institutions the listed accounts belong to. */
export function institutionIds(profiles: ListedProfile[]): string[] {
  return [...new Set(profiles.map((p) => p.licensee_id).filter((id): id is string => !!id))];
}

/**
 * Keeps accounts with no institution (unchanged behaviour) and institution accounts whose
 * institution the caller fully covers. Anything not positively covered is left out.
 */
export function visibleProfiles<T extends ListedProfile>(profiles: T[], covered: ReadonlySet<string>, isSuperAdmin: boolean): T[] {
  if (isSuperAdmin) return profiles;
  return profiles.filter((p) => !p.licensee_id || covered.has(p.licensee_id));
}
