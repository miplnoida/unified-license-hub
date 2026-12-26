/* eslint-disable react-refresh/only-export-components -- helpers are kept beside the screen that owns them; this rule concerns live reload while developing only */
import { useEffect, useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { Checkbox } from '@/components/ui/checkbox';
import { PolicyDialog } from '@/components/content/PolicyDialog';
import { usePublishedPolicyPage } from '@/hooks/useContentPages';
import { policyPageByKey, type PolicyPageKey } from '@/lib/policyPages';
import {
  POLICY_CONSENT_UNAVAILABLE_MESSAGE,
  POLICY_CONSENT_UPDATED_MESSAGE,
  policyConsentAvailable,
  policyConsentIsCurrent,
  policyConsentSentence,
  type PolicyConsentKind,
  type PolicyVersions,
} from '@/lib/policyConsent';
import { cn } from '@/lib/utils';

/** The published versions consent would be given for, and whether it can be given at all. */
export function usePolicyConsentDocuments() {
  const terms = usePublishedPolicyPage('terms_conditions');
  const privacy = usePublishedPolicyPage('privacy_policy');
  const versions: PolicyVersions = {
    terms: terms.data?.version_number ?? null,
    privacy: privacy.data?.version_number ?? null,
  };
  const loading = terms.isLoading || privacy.isLoading;
  return { versions, loading, unavailable: !loading && !policyConsentAvailable(versions) };
}

interface Props {
  kind: PolicyConsentKind;
  checked: boolean;
  onCheckedChange: (checked: boolean) => void;
  /** Shown under the tick box after an attempt to continue without consent. */
  error?: string | null;
  id?: string;
  disabled?: boolean;
  className?: string;
}

/**
 * The single consent tick box used before registration and before an
 * application is submitted. Registration opens documents in new tabs;
 * application review uses a popup. Neither action ticks the box.
 */
export function PolicyConsent({ kind, checked, onCheckedChange, error, id = 'policy-consent', disabled, className }: Props) {
  const { versions, loading, unavailable } = usePolicyConsentDocuments();
  const [openPage, setOpenPage] = useState<PolicyPageKey | null>(null);
  const [updated, setUpdated] = useState(false);
  const accepted = useRef<PolicyVersions | null>(null);
  const sentence = policyConsentSentence(kind);

  // A tick given for an earlier version is withdrawn when either document is republished.
  useEffect(() => {
    if (!checked) { accepted.current = null; return; }
    if (loading) return;
    if (!accepted.current) { accepted.current = versions; return; }
    if (!policyConsentIsCurrent(accepted.current, versions)) {
      accepted.current = null;
      setUpdated(true);
      onCheckedChange(false);
    }
  }, [checked, loading, versions.terms, versions.privacy]); // eslint-disable-line react-hooks/exhaustive-deps

  const linkClassName = 'font-medium text-primary underline underline-offset-2 hover:no-underline focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring rounded-sm';
  const link = (pageKey: PolicyPageKey, text: string) => kind === 'registration' ? (
    <Link to={policyPageByKey(pageKey).publicPath} target="_blank" rel="noopener noreferrer" className={linkClassName}>
      {text}
    </Link>
  ) : (
    <button
      type="button"
      className={linkClassName}
      onClick={() => setOpenPage(pageKey)}
    >
      {text}
    </button>
  );

  const message = unavailable ? POLICY_CONSENT_UNAVAILABLE_MESSAGE : error || (updated && !checked ? POLICY_CONSENT_UPDATED_MESSAGE : null);

  return (
    <div className={cn('space-y-1.5', className)} data-testid="policy-consent">
      <div className="flex items-start gap-3">
        <Checkbox
          id={id}
          className="mt-0.5"
          checked={checked}
          disabled={disabled || unavailable || loading}
          aria-labelledby={`${id}-text`}
          aria-invalid={!!message && !checked}
          aria-describedby={message ? `${id}-message` : undefined}
          onCheckedChange={(v) => { setUpdated(false); onCheckedChange(v === true); }}
        />
        <p id={`${id}-text`} className="text-sm leading-relaxed text-foreground">
          {sentence.before}{link('terms_conditions', 'Terms & Conditions')}{sentence.between}{link('privacy_policy', 'Privacy Policy')}{sentence.after}
        </p>
      </div>
      {message && (
        <p id={`${id}-message`} role="alert" className="pl-7 text-sm text-destructive">{message}</p>
      )}
      {openPage && (
        <PolicyDialog pageKey={openPage} open onOpenChange={(o) => { if (!o) setOpenPage(null); }} />
      )}
    </div>
  );
}
