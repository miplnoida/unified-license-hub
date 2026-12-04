-- ITEM E (DEF-E4-37) - PREPARED, NOT APPLIED. Held until staff regulator assignments exist:
-- 3 Dec 2026 recount: 55 staff accounts (51 active); 2 Super Administrators; 4 hold a regulator scope;
-- 49 others hold none (45 active). Applying now would refuse those 49 on every institution operation.
-- No regulator is assigned automatically.

-- supervisory_entity_scope_permits (current text: supervisory_entity_scope_permits.before.sql)
CREATE OR REPLACE FUNCTION public.supervisory_entity_scope_permits(_uid uuid, _entity_id uuid)
 RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT _entity_id IS NULL
      OR public.is_super_admin(_uid)
      OR (public.sec_actor_covers_entity(_uid, _entity_id)
          AND (public.has_permission(_uid, 'supervisory_spine', 'view_all_entities')
            OR public.has_permission(_uid, 'prudential_supervision', 'view_all_entities')
            OR public.user_has_entity_assignment(_uid, _entity_id)));
$function$;

-- regulatory_scope_allows (9-argument form; current text: regulatory_scope_allows.before.sql).
-- One added statement directly after the record scope is derived (after "IF scope IS NULL THEN RETURN false; END IF;"):
--     IF NOT public.sec_actor_covers_entity(_user_id, _entity_id) THEN RETURN false; END IF;
-- The full replacement text is produced from the saved definition at apply time so no intervening change is lost.

-- Tests to run in a cancelled transaction before applying: officer covering all regulators allowed;
-- officer covering one of two refused; officer with none refused; Super Administrator allowed;
-- records without an institution unchanged.
-- ROLLBACK: restore both *.before.sql texts verbatim (these routines grant nothing to signed-out roles).
