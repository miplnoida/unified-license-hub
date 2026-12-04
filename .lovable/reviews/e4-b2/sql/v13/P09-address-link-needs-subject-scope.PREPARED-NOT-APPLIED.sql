-- PREPARED, NOT APPLIED. Package v13, item P09. Apply only after the owner's approval.
-- Proposing an address link requires that the subject (institution, establishment or person) is inside the scope of the proposer, using the same rule that decides who can see the link. Side effect: the batch project-sources action stops with an error for staff who do not cover every source subject; Super Administrators are unaffected.
-- Rollback: re-create the routine without the scope check (reopens the finding).

CREATE OR REPLACE FUNCTION public.address_usage_propose(_address_id uuid, _subject_kind text, _subject_id uuid, _usage_type text, _effective_from date DEFAULT CURRENT_DATE, _source_kind text DEFAULT 'MANUAL'::text, _source_id uuid DEFAULT NULL::uuid, _source_detail text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE _uid uuid; _id uuid;
BEGIN
  _uid := public.address_require('propose');

  IF NOT public.is_super_admin(_uid)
     AND NOT public.address_usage_visible(_uid, _subject_kind, _subject_id) THEN
    RAISE EXCEPTION 'ADDRESS_SUBJECT_OUT_OF_SCOPE: the subject is outside your scope' USING ERRCODE = '42501';
  END IF;

  SELECT id INTO _id FROM public.address_usages
   WHERE address_id = _address_id AND subject_kind = _subject_kind
     AND subject_id = _subject_id AND usage_type = _usage_type
     AND effective_from = _effective_from;
  IF _id IS NOT NULL THEN RETURN _id; END IF;  -- idempotent

  INSERT INTO public.address_usages (address_id, subject_kind, subject_id, usage_type,
                                     effective_from, source_kind, source_id, source_detail, created_by)
  VALUES (_address_id, _subject_kind, _subject_id, _usage_type,
          _effective_from, _source_kind, _source_id, _source_detail, _uid)
  RETURNING id INTO _id;

  PERFORM public.address_audit(_uid, 'address_usage.proposed', 'address_usage', _id, NULL,
    jsonb_build_object('address_id', _address_id, 'subject_kind', _subject_kind,
                       'subject_id', _subject_id, 'usage_type', _usage_type,
                       'effective_from', _effective_from, 'source_kind', _source_kind), NULL);
  RETURN _id;
END $function$;
