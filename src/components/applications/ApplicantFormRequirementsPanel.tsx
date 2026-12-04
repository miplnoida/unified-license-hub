import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { AlertTriangle, CheckCircle2, ClipboardList } from 'lucide-react';
import { cn } from '@/lib/utils';
import { FormRequirementList } from '@/components/applications/FormRequirementList';
import type { ApplicantRequirementsStatus } from '@/lib/licensingReadiness';

interface Props {
  applicationId: string;
  linkableTemplateIds?: string[];
  /** Hide the panel when every form is settled (used on pages that already list forms). */
  hideWhenClear?: boolean;
}

/**
 * The applicant's view of the same server diagnosis the regulator sees for
 * forms and documents. Nothing about other prerequisites is requested.
 */
export function ApplicantFormRequirementsPanel({ applicationId, linkableTemplateIds, hideWhenClear = false }: Props) {
  const { data, isLoading, isError } = useQuery({
    queryKey: ['application-requirements-status', applicationId],
    enabled: !!applicationId,
    queryFn: async () => {
      const { data, error } = await supabase.rpc('application_requirements_status_view', {
        _application_id: applicationId,
      });
      if (error) throw error;
      return data as unknown as ApplicantRequirementsStatus;
    },
  });

  if (isLoading) return null;

  if (isError || !data) {
    return (
      <section className="rounded-lg border border-border bg-card p-4 text-sm" role="status">
        <div className="flex items-center gap-2 font-medium text-foreground">
          <AlertTriangle className="h-4 w-4 text-warning" /> Form status could not be checked
        </div>
        <p className="mt-1 text-muted-foreground">
          The status of your required forms is unavailable right now. Your forms are still checked when you submit.
        </p>
      </section>
    );
  }

  const requirements = Array.isArray(data.requirements) ? data.requirements : [];
  if (requirements.length === 0) return null;

  const outstanding = requirements.filter((r) => r.blocking);
  if (hideWhenClear && outstanding.length === 0) return null;
  const clear = outstanding.length === 0;

  return (
    <section
      className={cn('rounded-lg border bg-card p-4 text-sm', clear ? 'border-success/40' : 'border-border')}
      data-testid="applicant-form-requirements"
    >
      <div className="mb-3 flex items-center gap-2 font-display font-semibold text-foreground">
        {clear ? <CheckCircle2 className="h-4 w-4 text-success" /> : <ClipboardList className="h-4 w-4 text-primary" />}
        {clear
          ? 'All required forms are submitted'
          : `${outstanding.length} of ${requirements.filter((r) => r.is_required).length} required form(s) need attention`}
      </div>
      <FormRequirementList
        applicationId={applicationId}
        requirements={requirements}
        linkableTemplateIds={linkableTemplateIds}
        allowFormLinks={data.can_edit === true}
        formLinkLabel="Complete this form"
      />
      {!clear && data.can_edit !== true && (
        <p className="mt-3 text-xs text-muted-foreground">
          This application is with the regulator and cannot be edited unless a correction is requested.
        </p>
      )}
    </section>
  );
}
