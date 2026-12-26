// All-regulators rule for the Web Users listing: an institution's accounts are listed only to a
// Super Administrator or an officer assigned to every regulator of that institution.
// Internal staff accounts are listed only to an officer who covers the regulator that account
// names. Pure helpers shared by the function and its test.

export interface ListedProfile {
  licensee_id?: string | null;
  regulator_id?: string | null;
  [key: string]: unknown;
}

/** Distinct institutions the listed accounts belong to. */
export function institutionIds(profiles: ListedProfile[]): string[] {
  return [...new Set(profiles.map((p) => p.licensee_id).filter((id): id is string => !!id))];
}

/** Distinct regulators named by the accounts that belong to no institution (internal staff). */
export function staffRegulatorIds(profiles: ListedProfile[]): string[] {
  return [
    ...new Set(
      profiles
        .filter((p) => !p.licensee_id)
        .map((p) => p.regulator_id)
        .filter((id): id is string => !!id),
    ),
  ];
}

/**
 * Keeps institution accounts whose institution the caller fully covers, and staff accounts
 * whose regulator the caller covers. A staff account that names no regulator cannot be scoped
 * by regulator, so it stays visible; anything positively named and not covered is left out.
 */
export function visibleProfiles<T extends ListedProfile>(
  profiles: T[],
  covered: ReadonlySet<string>,
  coveredRegulators: ReadonlySet<string>,
  isSuperAdmin: boolean,
): T[] {
  if (isSuperAdmin) return profiles;
  return profiles.filter((p) => {
    if (p.licensee_id) return covered.has(p.licensee_id);
    const regulator = p.regulator_id;
    return !regulator || coveredRegulators.has(regulator);
  });
}
