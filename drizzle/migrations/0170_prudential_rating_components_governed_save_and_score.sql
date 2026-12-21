-- DEF-M10-05: assessment rating components could not be configured anywhere, so a financial assessment
-- had no component set to rate and no component score. This adds a governed save (authority, checks, audit)
-- and a read-only weighted score. The overall rating stays a human decision.

ALTER TABLE public.prudential_assessment_components
  ADD CONSTRAINT prudential_assessment_components_code_not_blank CHECK (btrim(code) <> ''),
  ADD CONSTRAINT prudential_assessment_components_label_not_blank CHECK (btrim(label) <> ''),
  ADD CONSTRAINT prudential_assessment_components_weight_range CHECK (weight IS NULL OR (weight > 0 AND weight <= 100));

CREATE UNIQUE INDEX IF NOT EXISTS prudential_assessment_components_unique_active_code
  ON public.prudential_assessment_components (COALESCE(sector_id, '00000000-0000-0000-0000-000000000000'::uuid), lower(code))
  WHERE is_active;

CREATE INDEX IF NOT EXISTS idx_prudential_assessment_components_sector
  ON public.prudential_assessment_components (sector_id);

CREATE OR REPLACE FUNCTION public.prudential_assessment_component_save(
  _payload jsonb, _component_id uuid DEFAULT NULL, _reason text DEFAULT NULL)
 RETURNS public.prudential_assessment_components
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_before public.prudential_assessment_components;
  v_after public.prudential_assessment_components;
  v_code text; v_label text; v_weight numeric; v_sector uuid; v_active boolean; v_sort integer;
BEGIN
  PERFORM public.enforce_permission('prudential_supervision','manage_config');
  IF _component_id IS NOT NULL THEN
    SELECT * INTO v_before FROM public.prudential_assessment_components WHERE id = _component_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'rating component % not found', _component_id USING ERRCODE='P0002'; END IF;
  END IF;

  v_code   := lower(btrim(COALESCE(_payload->>'code', v_before.code, '')));
  v_label  := btrim(COALESCE(_payload->>'label', v_before.label, ''));
  v_weight := COALESCE((_payload->>'weight')::numeric, v_before.weight);
  v_sector := CASE WHEN _component_id IS NULL THEN (_payload->>'sector_id')::uuid ELSE v_before.sector_id END;
  v_active := COALESCE((_payload->>'is_active')::boolean, v_before.is_active, true);
  v_sort   := COALESCE((_payload->>'sort_order')::integer, v_before.sort_order, 100);

  IF v_code = '' OR v_code !~ '^[a-z][a-z0-9_]*$' THEN
    RAISE EXCEPTION 'COMPONENT_INVALID: the code must start with a letter and use only letters, digits and underscores' USING ERRCODE='22023';
  END IF;
  IF _component_id IS NOT NULL AND v_code <> lower(v_before.code) THEN
    RAISE EXCEPTION 'COMPONENT_INVALID: the code of a saved component cannot be changed' USING ERRCODE='22023';
  END IF;
  IF v_label = '' THEN
    RAISE EXCEPTION 'COMPONENT_INVALID: a label is required' USING ERRCODE='22023';
  END IF;
  IF v_weight IS NULL OR v_weight <= 0 OR v_weight > 100 THEN
    RAISE EXCEPTION 'COMPONENT_INVALID: the weight must be above 0 and no more than 100' USING ERRCODE='22023';
  END IF;
  IF v_sector IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.sectors s WHERE s.id = v_sector) THEN
    RAISE EXCEPTION 'COMPONENT_INVALID: the selected sector does not exist' USING ERRCODE='22023';
  END IF;
  IF v_active AND EXISTS (
       SELECT 1 FROM public.prudential_assessment_components c
        WHERE c.is_active AND lower(c.code) = v_code
          AND c.sector_id IS NOT DISTINCT FROM v_sector
          AND (_component_id IS NULL OR c.id <> _component_id)) THEN
    RAISE EXCEPTION 'COMPONENT_DUPLICATE: an active component with this code already exists for this sector' USING ERRCODE='23505';
  END IF;

  IF _component_id IS NOT NULL THEN
    UPDATE public.prudential_assessment_components c
       SET label = v_label,
           description = COALESCE(_payload->>'description', c.description),
           weight = v_weight, sort_order = v_sort, is_active = v_active, updated_at = now()
     WHERE c.id = _component_id
     RETURNING * INTO v_after;
  ELSE
    INSERT INTO public.prudential_assessment_components
      (code, label, description, sector_id, weight, sort_order, is_active, created_by)
    VALUES (v_code, v_label, NULLIF(btrim(COALESCE(_payload->>'description','')), ''), v_sector,
            v_weight, v_sort, v_active, auth.uid())
    RETURNING * INTO v_after;
  END IF;

  PERFORM public.prudential_audit_event('prudential_rating_component_saved','prudential_assessment_component', v_after.id,
    to_jsonb(v_before), to_jsonb(v_after), jsonb_build_object('config','rating_component'), _reason,
    CASE WHEN _component_id IS NULL THEN 'CREATE'::public.compliance_audit_action ELSE 'UPDATE'::public.compliance_audit_action END);
  RETURN v_after;
END $function$;

REVOKE ALL ON FUNCTION public.prudential_assessment_component_save(jsonb, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_assessment_component_save(jsonb, uuid, text) TO authenticated, service_role;

-- Configuration is written only through the governed routine above.
DROP POLICY IF EXISTS prudential_assessment_components_write ON public.prudential_assessment_components;
REVOKE INSERT, UPDATE, DELETE ON public.prudential_assessment_components FROM authenticated, anon;

-- Weighted component score of one assessment. Runs with the caller's own read rights.
-- Grade = leading digit of the rating (1 strongest .. 5 weakest); score = sum(weight * grade) / sum(weight)
-- over the applicable component set (sector set if one exists, otherwise the all-sectors set).
CREATE OR REPLACE FUNCTION public.prudential_assessment_component_score(_assessment_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SECURITY INVOKER
 SET search_path TO 'public'
AS $function$
  WITH a AS (
    SELECT pa.id, l.sector_id
      FROM public.prudential_assessments pa
      JOIN public.licensees l ON l.id = pa.entity_id
     WHERE pa.id = _assessment_id
  ),
  comps AS (
    SELECT c.code, c.label, c.weight, c.sort_order
      FROM public.prudential_assessment_components c, a
     WHERE c.is_active
       AND ( c.sector_id = a.sector_id
          OR ( c.sector_id IS NULL
               AND NOT EXISTS (SELECT 1 FROM public.prudential_assessment_components s
                                WHERE s.is_active AND s.sector_id = a.sector_id)))
  ),
  rated AS (
    SELECT c.code, c.label, c.weight, c.sort_order,
           CASE WHEN r.rating ~ '^[1-5]' THEN substr(r.rating, 1, 1)::numeric END AS grade
      FROM comps c
      LEFT JOIN public.prudential_assessment_component_ratings r
             ON r.assessment_id = _assessment_id AND r.component_code = c.code
  )
  SELECT jsonb_build_object(
    'components_total', count(*),
    'components_rated', count(grade),
    'weight_total', COALESCE(sum(weight), 0),
    'complete', count(*) > 0 AND count(*) = count(grade),
    'score', CASE WHEN count(*) > 0 AND count(*) = count(grade) AND sum(weight) > 0
                  THEN round(sum(weight * grade) / sum(weight), 2) END,
    'components', COALESCE(jsonb_agg(jsonb_build_object('code', code, 'label', label, 'weight', weight, 'grade', grade)
                                     ORDER BY sort_order, code), '[]'::jsonb))
    FROM rated;
$function$;

REVOKE ALL ON FUNCTION public.prudential_assessment_component_score(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.prudential_assessment_component_score(uuid) TO authenticated, service_role;