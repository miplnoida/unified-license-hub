import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';

export interface FpaAssessmentTypeBucket {
  type: string;
  count: number;
  total: number;
}

export interface FpaDashboardMetrics {
  individuals: number;
  activeAssessments: number;
  openFindings: number;
  /** High-severity findings not yet finalized (confirmed or cleared) by a reviewer — the actionable risk indicator. */
  openHighSeverityFindings: number;
  /** Conditions not yet satisfied or waived — includes overdue ones, which are still "active". */
  activeConditions: number;
  assessmentTypeData: FpaAssessmentTypeBucket[];
}

/**
 * Fit & Proper metrics shared by FpaDashboard.tsx and the cross-module
 * supervisory dashboard, so both surfaces always report the same numbers.
 */
export function useFpaDashboardMetrics(enabled = true) {
  return useQuery<FpaDashboardMetrics>({
    queryKey: ['fpa_dashboard_metrics'],
    enabled,
    queryFn: async () => {
      // One caller-scoped summary instead of six list reads: every total is counted in the
      // database under the reader's own access rules.
      const { data, error } = await (supabase as any).rpc('fp_dashboard_metrics');
      if (error) throw error;
      const m = (data ?? {}) as Record<string, unknown>;
      const total = Number(m.assessmentTotal ?? 0);
      const types = Array.isArray(m.assessmentTypes) ? (m.assessmentTypes as Array<{ type: string; count: number }>) : [];

      return {
        individuals: Number(m.individuals ?? 0),
        activeAssessments: Number(m.activeAssessments ?? 0),
        openFindings: Number(m.openFindings ?? 0),
        openHighSeverityFindings: Number(m.openHighSeverityFindings ?? 0),
        activeConditions: Number(m.activeConditions ?? 0),
        assessmentTypeData: types.map((t) => ({ type: String(t.type), count: Number(t.count), total })),
      };
    },
  });
}
