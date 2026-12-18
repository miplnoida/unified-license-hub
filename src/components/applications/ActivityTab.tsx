import { useQuery } from '@tanstack/react-query';
import { History, Loader2 } from 'lucide-react';
import { EntityTimeline } from '@/components/shared/EntityTimeline';
import { Badge } from '@/components/ui/badge';
import { Card, CardContent } from '@/components/ui/card';
import { supabase } from '@/integrations/supabase/client';
import { CATEGORY_CLASSES } from '@/lib/auditLabels';
import { describeApplicantActivity, type ApplicantActivityRow } from '@/lib/applicantActivity';

/**
 * Application-scoped activity trail. Staff read the full audit trail through
 * `<EntityTimeline>`; applicants cannot read audit records, so they get the
 * key steps from the applicant-safe `application_applicant_activity` lookup
 * (no officer names, remarks or step names).
 */
export function ActivityTab({ applicationId, applicantView = false }: { applicationId: string; applicantView?: boolean }) {
  if (applicantView) return <ApplicantActivity applicationId={applicationId} />;
  return (
    <EntityTimeline
      entityType="application"
      entityId={applicationId}
      metadataKeys={['application_id']}
    />
  );
}

function ApplicantActivity({ applicationId }: { applicationId: string }) {
  const { data, isLoading, isError } = useQuery({
    queryKey: ['applicant-application-activity', applicationId],
    queryFn: async (): Promise<ApplicantActivityRow[]> => {
      const { data, error } = await supabase.rpc('application_applicant_activity' as any, {
        _application_id: applicationId,
      });
      if (error) throw error;
      return (data as ApplicantActivityRow[]) ?? [];
    },
  });

  const rows = (data ?? [])
    .map((row) => ({ row, d: describeApplicantActivity(row) }))
    .filter((x) => x.d !== null)
    // The final decision is recorded in the same instant as its last review level; list it on top.
    .sort((a, b) =>
      a.row.created_at === b.row.created_at
        ? Number(b.row.action === 'application.approved') - Number(a.row.action === 'application.approved')
        : 0,
    );

  let body: React.ReactNode;
  if (isLoading) {
    body = (
      <div className="py-4 flex justify-center">
        <Loader2 className="h-5 w-5 animate-spin text-muted-foreground" />
      </div>
    );
  } else if (isError) {
    body = (
      <p role="alert" className="py-4 text-center text-sm text-destructive">
        Activity could not be loaded. Please try again.
      </p>
    );
  } else if (rows.length === 0) {
    body = <p className="py-4 text-center text-sm text-muted-foreground">No activity recorded yet.</p>;
  } else {
    body = (
      <>
        <div className="flex items-center gap-2 mb-4">
          <History className="h-4 w-4 text-primary" />
          <h3 className="text-sm font-semibold">Activity</h3>
          <span className="text-xs text-muted-foreground">({rows.length})</span>
        </div>
        <ol className="relative border-l border-border pl-5 space-y-4">
          {rows.map(({ row, d }) => (
            <li key={row.id} className="relative">
              <span className="absolute -left-[27px] top-1 h-3 w-3 rounded-full bg-primary ring-4 ring-background" />
              <div className="flex items-center flex-wrap gap-2">
                <Badge variant="outline" className={CATEGORY_CLASSES[d!.category]}>
                  {d!.label}
                </Badge>
                <span className="text-xs text-muted-foreground">{new Date(row.created_at).toLocaleString()}</span>
              </div>
              <div className="text-xs text-muted-foreground mt-1">
                by <span className="text-foreground">{d!.actor}</span>
              </div>
            </li>
          ))}
        </ol>
      </>
    );
  }

  return (
    <Card>
      <CardContent className="pt-6">{body}</CardContent>
    </Card>
  );
}
