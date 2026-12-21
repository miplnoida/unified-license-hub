/**
 * Whether a Fit & Proper condition holds back licence approval. Mirrors the
 * server rule `fp_pre_licensing_outstanding`, which stays the authority:
 * a condition recorded before this distinction existed (null) is treated as
 * "before licensing", so nothing is silently loosened.
 */
export function isPreLicensingCondition(flag: boolean | null | undefined): boolean {
  return flag !== false;
}

export function conditionTimingLabel(flag: boolean | null | undefined): string {
  return isPreLicensingCondition(flag) ? 'Before licensing' : 'Ongoing';
}

/** Does this condition currently hold back licence approval? */
export function conditionBlocksLicensing(c: { pre_licensing_required?: boolean | null; status: string }): boolean {
  return isPreLicensingCondition(c.pre_licensing_required) && !['satisfied', 'waived'].includes(c.status);
}
