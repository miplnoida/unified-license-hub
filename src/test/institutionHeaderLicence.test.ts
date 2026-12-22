import { describe, expect, it } from 'vitest';
import { institutionHeaderLicence } from '@/lib/institutionHeaderLicence';

const lic = (n: string, status: string, created_at: string) => ({ id: n, license_number: n, status, created_at });

describe('licence shown beside an institution name', () => {
  it('shows the licence in force, not the first one issued', () => {
    const shown = institutionHeaderLicence([
      lic('LIC-173', 'surrendered', '2026-12-21T12:13:00Z'),
      lic('LIC-174', 'revoked', '2026-12-21T12:16:00Z'),
      lic('LIC-175', 'active', '2026-12-22T07:14:00Z'),
    ]);
    expect(shown?.license_number).toBe('LIC-175');
  });
  it('prefers a licence in force over a newer ended one', () => {
    const shown = institutionHeaderLicence([lic('LIC-1', 'active', '2026-01-01T00:00:00Z'), lic('LIC-2', 'revoked', '2026-06-01T00:00:00Z')]);
    expect(shown?.license_number).toBe('LIC-1');
  });
  it('falls back to the most recent licence when none is in force', () => {
    const shown = institutionHeaderLicence([lic('LIC-1', 'expired', '2026-01-01T00:00:00Z'), lic('LIC-2', 'surrendered', '2026-06-01T00:00:00Z')]);
    expect(shown?.license_number).toBe('LIC-2');
  });
  it('shows nothing when the institution has no licence', () => {
    expect(institutionHeaderLicence([])).toBeNull();
  });
});
