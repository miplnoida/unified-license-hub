-- Module 19 (T19-07-A): the dashboard's Fit & Proper totals in one caller-scoped request.
-- SECURITY INVOKER: every count is taken under the caller's existing row-level rules.
CREATE OR REPLACE FUNCTION public.fp_dashboard_metrics()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  WITH a AS (
    SELECT COALESCE(assessment_type, 'unknown') AS t,
           count(*) AS n,
           count(*) FILTER (WHERE status NOT IN ('closed', 'determined')) AS act
      FROM public.fp_assessments
     GROUP BY 1
  ), f AS (
    SELECT count(*) FILTER (WHERE resolution_status = 'open') AS open_n,
           count(*) FILTER (WHERE severity = 'high'
                              AND resolution_status NOT IN ('confirmed', 'false_positive')) AS high_n
      FROM public.fp_findings
  )
  SELECT jsonb_build_object(
    'individuals', (SELECT count(*) FROM public.fp_individuals),
    'activeAssessments', COALESCE((SELECT sum(act) FROM a), 0),
    'assessmentTotal', COALESCE((SELECT sum(n) FROM a), 0),
    'assessmentTypes', COALESCE((SELECT jsonb_agg(jsonb_build_object('type', t, 'count', n) ORDER BY n DESC, t) FROM a), '[]'::jsonb),
    'openFindings', (SELECT open_n FROM f),
    'openHighSeverityFindings', (SELECT high_n FROM f),
    'activeConditions', (SELECT count(*) FROM public.fp_conditions WHERE status IN ('open', 'overdue'))
  );
$$;

REVOKE ALL ON FUNCTION public.fp_dashboard_metrics() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fp_dashboard_metrics() TO authenticated;