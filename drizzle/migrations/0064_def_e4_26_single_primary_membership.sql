-- DEF-E4-26: one active approved Primary User per institution, enforced in the membership store.
CREATE OR REPLACE FUNCTION public.trg_single_primary_membership()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_primary boolean;
BEGIN
  IF NEW.status IS DISTINCT FROM 'APPROVED' THEN RETURN NEW; END IF;
  IF NEW.effective_to IS NOT NULL AND NEW.effective_to <= now() THEN RETURN NEW; END IF;
  SELECT r.is_primary_representative INTO v_primary FROM public.entity_membership_roles r WHERE r.id = NEW.membership_role_id;
  IF NOT COALESCE(v_primary, false) THEN RETURN NEW; END IF;
  -- Already the current approved holder: an unrelated edit of the same row.
  IF TG_OP = 'UPDATE' AND OLD.status = 'APPROVED' AND OLD.membership_role_id = NEW.membership_role_id
     AND OLD.entity_id = NEW.entity_id AND OLD.user_id = NEW.user_id
     AND (OLD.effective_to IS NULL OR OLD.effective_to > now()) THEN RETURN NEW; END IF;
  -- The authorised replacement routine ends the outgoing holder itself.
  IF COALESCE(current_setting('app.primary_user_replacement', true), '') = 'on' THEN RETURN NEW; END IF;
  -- Same lock as the replacement routine, so two simultaneous attempts cannot both pass.
  PERFORM pg_advisory_xact_lock(hashtextextended('assign_primary_user:' || NEW.entity_id::text, 0));
  IF EXISTS (SELECT 1 FROM public.entity_user_memberships m
               JOIN public.entity_membership_roles r ON r.id = m.membership_role_id
              WHERE m.entity_id = NEW.entity_id AND m.user_id <> NEW.user_id AND m.id <> NEW.id
                AND m.status = 'APPROVED' AND r.is_primary_representative
                AND (m.effective_to IS NULL OR m.effective_to > now()))
     OR EXISTS (SELECT 1 FROM public.entity_user_access a
                 WHERE a.entity_id = NEW.entity_id AND a.user_id <> NEW.user_id
                   AND a.access_type = 'primary_user' AND a.is_active) THEN
    RAISE EXCEPTION 'PRIMARY_USER_EXISTS: this institution already has a Primary User; use the Primary User change process'
      USING ERRCODE = '23505';
  END IF;
  RETURN NEW;
END $function$;
REVOKE ALL ON FUNCTION public.trg_single_primary_membership() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_single_primary_membership ON public.entity_user_memberships;
CREATE TRIGGER trg_single_primary_membership
  BEFORE INSERT OR UPDATE OF status, membership_role_id, entity_id, user_id, effective_to ON public.entity_user_memberships
  FOR EACH ROW EXECUTE FUNCTION public.trg_single_primary_membership();

-- Self-verification; nothing persists. Any failed assertion aborts the migration.
DO $$
DECLARE v_single record; v_multi record; v_role uuid; v_hit boolean; v_before bigint; v_after bigint;
BEGIN
  SELECT count(*) INTO v_before FROM public.entity_user_memberships;
  SELECT id INTO v_role FROM public.entity_membership_roles WHERE is_primary_representative ORDER BY sort_order LIMIT 1;

  -- An institution with exactly one current Primary User.
  SELECT m.entity_id, m.user_id, m.id INTO v_single
    FROM public.entity_user_memberships m JOIN public.entity_membership_roles r ON r.id = m.membership_role_id
   WHERE m.status = 'APPROVED' AND r.is_primary_representative AND (m.effective_to IS NULL OR m.effective_to > now())
     AND (SELECT count(*) FROM public.entity_user_memberships m2 JOIN public.entity_membership_roles r2 ON r2.id = m2.membership_role_id
           WHERE m2.entity_id = m.entity_id AND m2.status = 'APPROVED' AND r2.is_primary_representative
             AND (m2.effective_to IS NULL OR m2.effective_to > now())) = 1
   LIMIT 1;
  IF v_single.entity_id IS NULL THEN RAISE EXCEPTION 'SELFTEST: no single-Primary institution'; END IF;

  -- T1: a second approved Primary User for that institution is refused.
  v_hit := false;
  BEGIN
    INSERT INTO public.entity_user_memberships (user_id, entity_id, membership_role_id, status, effective_from)
    VALUES (gen_random_uuid(), v_single.entity_id, v_role, 'APPROVED', current_date);
    RAISE EXCEPTION 'SELFTEST_ROLLBACK';
  EXCEPTION
    WHEN unique_violation THEN v_hit := SQLERRM LIKE 'PRIMARY_USER_EXISTS%';
    WHEN OTHERS THEN v_hit := false;
  END;
  IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST T1 failed'; END IF;

  -- T2: the existing holder's own record can still be edited.
  v_hit := false;
  BEGIN
    UPDATE public.entity_user_memberships SET status = 'APPROVED', effective_to = effective_to WHERE id = v_single.id;
    RAISE EXCEPTION 'SELFTEST_ROLLBACK';
  EXCEPTION WHEN OTHERS THEN v_hit := (SQLERRM = 'SELFTEST_ROLLBACK'); END;
  IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST T2 failed'; END IF;

  -- T3: an institution that already has two (legacy) keeps both rows editable.
  SELECT m.id INTO v_multi
    FROM public.entity_user_memberships m JOIN public.entity_membership_roles r ON r.id = m.membership_role_id
   WHERE m.status = 'APPROVED' AND r.is_primary_representative AND (m.effective_to IS NULL OR m.effective_to > now())
     AND (SELECT count(*) FROM public.entity_user_memberships m2 JOIN public.entity_membership_roles r2 ON r2.id = m2.membership_role_id
           WHERE m2.entity_id = m.entity_id AND m2.status = 'APPROVED' AND r2.is_primary_representative
             AND (m2.effective_to IS NULL OR m2.effective_to > now())) > 1
   LIMIT 1;
  IF v_multi.id IS NOT NULL THEN
    v_hit := false;
    BEGIN
      UPDATE public.entity_user_memberships SET status = 'APPROVED', effective_to = effective_to WHERE id = v_multi.id;
      RAISE EXCEPTION 'SELFTEST_ROLLBACK';
    EXCEPTION WHEN OTHERS THEN v_hit := (SQLERRM = 'SELFTEST_ROLLBACK'); END;
    IF NOT v_hit THEN RAISE EXCEPTION 'SELFTEST T3 failed'; END IF;
  END IF;

  SELECT count(*) INTO v_after FROM public.entity_user_memberships;
  IF v_after <> v_before THEN RAISE EXCEPTION 'SELFTEST: membership count changed'; END IF;
END $$;