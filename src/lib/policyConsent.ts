/**
 * One rule for the Terms & Conditions / Privacy Policy consent asked before
 * registration and before an application is submitted.
 */
import { policyLinksInLabel, policyPagePathForLabel } from '@/lib/policyPages';

export type PolicyConsentKind = 'registration' | 'application';

export const POLICY_CONSENT_REQUIRED_MESSAGE =
  'Please agree to the Terms & Conditions and acknowledge the Privacy Policy to continue.';
export const POLICY_CONSENT_UNAVAILABLE_MESSAGE =
  'The Terms & Conditions and Privacy Policy are not available right now, so you cannot continue yet. Please try again later.';
export const POLICY_CONSENT_UPDATED_MESSAGE =
  'The Terms & Conditions or Privacy Policy has been updated. Please read and accept the latest version.';

/** The sentence beside the tick box, split around its two links. */
export function policyConsentSentence(kind: PolicyConsentKind): { before: string; between: string; after: string } {
  return {
    before: 'I have read and agree to the ',
    between: ' and acknowledge the ',
    after: kind === 'application' ? ' applicable to this application.' : '.',
  };
}

export interface PolicyVersions { terms: number | null; privacy: number | null }

/** Both documents must be published before consent can be given. */
export function policyConsentAvailable(versions: PolicyVersions): boolean {
  return !!versions.terms && !!versions.privacy;
}

/** A tick given for earlier versions no longer counts once either document is republished. */
export function policyConsentIsCurrent(accepted: PolicyVersions | null, current: PolicyVersions): boolean {
  return !!accepted && accepted.terms === current.terms && accepted.privacy === current.privacy;
}

/**
 * An existing declaration that only asks for the Terms & Conditions or the
 * Privacy Policy is already covered by the shared consent tick box, so it is
 * not asked a second time. Any other declaration is kept.
 */
export function declarationCoveredByPolicyConsent(decl: { label?: string | null; linkLabel?: string | null }): boolean {
  if (policyPagePathForLabel(decl.linkLabel)) return true;
  return policyLinksInLabel(decl.label).length > 0;
}
