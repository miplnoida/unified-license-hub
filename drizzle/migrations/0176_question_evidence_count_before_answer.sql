CREATE OR REPLACE FUNCTION public.supervisory_assessment_question_evidence_count(_assessment_id uuid, _question_id uuid)
 RETURNS integer
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  -- A question with linked evidence but no saved answer yet has no response row;
  -- the legacy-reference term must then count as zero, not turn the total into NULL.
  SELECT (SELECT count(*)::int FROM public.supervisory_assessment_question_evidence e
            WHERE e.assessment_id = _assessment_id AND e.methodology_question_id = _question_id)
       + COALESCE((SELECT public.jsonb_array_len_safe(r.evidence_refs)
            FROM public.supervisory_assessment_question_response r
           WHERE r.assessment_id = _assessment_id AND r.methodology_question_id = _question_id), 0);
$function$;