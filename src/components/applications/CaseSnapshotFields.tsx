/**
 * Case Snapshot fields (Details tab)
 *
 * Shows the identity / status facts that used to live in the Decision tab's
 * "Case Snapshot" block. Only the fields that are NOT already shown on the
 * Details tab are rendered here (application number, licence type, taxonomy,
 * created/submitted dates stay where they are), so nothing is duplicated.
 */
import { useEffect, useState } from 'react';
import { fetchProfileName } from '@/lib/profileNames';
import { supabase } from '@/integrations/supabase/client';
import { APPLICATION_STATUS_LABELS } from '@/types/platform';

interface Props {
  application: any;
}

function Field({ label, value }: { label: string; value: string }) {
  return (
    <div>
      <p className="text-sm text-muted-foreground">{label}</p>
      <p className="text-sm font-medium break-words">{value}</p>
    </div>
  );
}

export function CaseSnapshotFields({ application }: Props) {
  const appData = (application?.data as any) || {};
  const [applicant, setApplicant] = useState<any>(null);

  useEffect(() => {
    let cancelled = false;
    (async () => {
      const applicantId = application?.applicant_id as string | undefined;
      if (!applicantId) return;
      const [{ data: profile }, { data: preUser }] = await Promise.all([
        fetchProfileName(applicantId),
        supabase.from('pre_license_users').select('full_name, email').eq('id', applicantId).maybeSingle(),
      ]);
      if (cancelled) return;
      setApplicant((profile as any) || (preUser as any) || null);
    })();
    return () => { cancelled = true; };
  }, [application?.id, application?.applicant_id]);

  const applicantLabel =
    applicant?.full_name ||
    applicant?.email ||
    (appData.applicant_name as string) ||
    (appData.full_name as string) ||
    (appData.email as string) ||
    '—';
  const applicantEmail = applicant?.email || (appData.email as string) || null;
  const entityName =
    (appData.company_name as string) ||
    (appData.entity_name as string) ||
    (appData.organization_name as string) ||
    null;

  return (
    <>
      <Field
        label="Status"
        value={
          APPLICATION_STATUS_LABELS[application?.status as keyof typeof APPLICATION_STATUS_LABELS] ||
          application?.status ||
          '—'
        }
      />
      {/* Applicant / entity identity is rendered by ApplicantLicenseeIdentity
          on the Details tab, so it is not repeated here. */}

    </>
  );
}

export default CaseSnapshotFields;
