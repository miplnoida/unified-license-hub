export interface HeaderLicence {
  id: string;
  license_number: string | null;
  status: string | null;
  created_at?: string | null;
}

const IN_FORCE = ['active', 'suspended'];

/**
 * The licence an institution page shows beside the institution's name. An institution can hold
 * several licences over time, so the first one issued is not necessarily the one in force:
 * a licence in force wins (newest first), otherwise the most recently issued one.
 */
export function institutionHeaderLicence<T extends HeaderLicence>(licences: T[]): T | null {
  if (licences.length === 0) return null;
  const newestFirst = [...licences].sort((a, b) => String(b.created_at ?? '').localeCompare(String(a.created_at ?? '')));
  return newestFirst.find(l => IN_FORCE.includes(String(l.status ?? '').toLowerCase())) ?? newestFirst[0];
}
