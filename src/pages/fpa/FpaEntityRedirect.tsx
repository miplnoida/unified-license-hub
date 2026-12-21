import { Navigate, useParams } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { supabase } from '@/integrations/supabase/client';
import { Loader2 } from 'lucide-react';
import { useUserDynamicPermissions } from '@/hooks/usePermissions';
import { EntityFitAndProperPanel } from '@/components/fit-and-proper/EntityFitAndProperPanel';

// Notifications for conditions/appeals/monitoring events carry that record's
// own id, but none of them have a standalone page — they're tabs inside the
// individual's profile. This resolves {type, id} to individual_id + the
// matching tab and forwards there, the same way FpaAssessmentRedirect does
// for fp_assessment notifications.
const TYPE_CONFIG: Record<string, { table: string; tab: string }> = {
  condition: { table: 'fp_conditions', tab: 'conditions' },
  appeal: { table: 'fp_appeals', tab: 'appeals' },
  monitoring_event: { table: 'fp_monitoring_events', tab: 'monitoring' },
  determination: { table: 'fp_determinations', tab: 'determinations' },
};

export default function FpaEntityRedirect() {
  const { type, id } = useParams<{ type: string; id: string }>();
  const config = type ? TYPE_CONFIG[type] : undefined;
  const { hasPermission, isLoading: permsLoading } = useUserDynamicPermissions();

  const { data, isLoading } = useQuery({
    queryKey: ['fp_entity_redirect', type, id],
    enabled: !!config && !!id,
    queryFn: async () => {
      const { data, error } = await supabase
        .from(config!.table as any)
        .select('individual_id')
        .eq('id', id!)
        .maybeSingle();
      if (error) throw error;
      return data as unknown as { individual_id: string | null } | null;
    },
  });

  // An organisation (licensee) id opens its Entity 360 Fit & Proper section for
  // users who may open the institution profile. Fit & Proper staff without that
  // profile permission get the same Fit & Proper position on its own page; the
  // server routine behind it decides, per institution, whether they may read it.
  if ((type === 'licensee' || type === 'entity') && id) {
    if (permsLoading) {
      return (
        <DashboardLayout>
          <div className="p-8 text-center text-muted-foreground">
            <Loader2 className="h-5 w-5 animate-spin inline mr-2" /> Loading…
          </div>
        </DashboardLayout>
      );
    }
    if (hasPermission('licensee_management', 'view')) {
      return <Navigate to={`/entities/${id}?section=fit_and_proper`} replace />;
    }
    return (
      <DashboardLayout>
        <div className="p-6 space-y-4 max-w-5xl">
          <h1 className="text-xl font-semibold">Institution — Fit &amp; Proper position</h1>
          <EntityFitAndProperPanel entityId={id} />
        </div>
      </DashboardLayout>
    );
  }

  if (!config) {
    return (
      <DashboardLayout>
        <div className="p-8 text-center text-muted-foreground">Unknown entity type.</div>
      </DashboardLayout>
    );
  }

  if (isLoading) {
    return (
      <DashboardLayout>
        <div className="p-8 text-center text-muted-foreground">
          <Loader2 className="h-5 w-5 animate-spin inline mr-2" /> Loading…
        </div>
      </DashboardLayout>
    );
  }

  if (data?.individual_id) {
    return <Navigate to={`/fpa/individuals/${data.individual_id}?tab=${config.tab}`} replace />;
  }

  return (
    <DashboardLayout>
      <div className="p-8 text-center text-muted-foreground">Record not found or access denied.</div>
    </DashboardLayout>
  );
}
