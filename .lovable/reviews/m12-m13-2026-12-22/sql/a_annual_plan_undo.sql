-- Undo for 0212 (annual supervisory plan and governed plan changes). Draft reference only; not a migration.
-- Run only after 0213-0217 and later changes that depend on these objects have been undone.
DROP VIEW IF EXISTS public.supervisory_plan_schedule;
DROP TRIGGER IF EXISTS trg_supervisory_plan_submit_guard ON public.supervisory_plan;
DROP FUNCTION IF EXISTS public.supervisory_plan_eligible_officers(_entity_id uuid);
DROP FUNCTION IF EXISTS public.supervisory_annual_plan_create(_period_label text, _title text, _objective text, _scope text, _start_date date, _target_completion date, _activities jsonb);
DROP FUNCTION IF EXISTS public.supervisory_plan_activity_set_status(_item_id uuid, _status text, _note text);
DROP FUNCTION IF EXISTS public.supervisory_plan_change_decide(_change_id uuid, _decision text, _reason text);
DROP FUNCTION IF EXISTS public.supervisory_plan_change_request(_plan_id uuid, _item_id uuid, _change_type text, _new_owner_id uuid, _new_due_date date, _new_scope text, _reason text);
DROP FUNCTION IF EXISTS public.supervisory_plan_change_apply(_change_id uuid, _actor uuid);
DROP FUNCTION IF EXISTS public.supervisory_plan_priority_for_rating(_rating text);
DROP FUNCTION IF EXISTS public.supervisory_plan_submit_guard();
-- Plan visibility back to the rule before 0212 (no institution/regulator scope clause).
ALTER POLICY supervisory_plan_read ON public.supervisory_plan USING (
  is_super_admin(auth.uid())
  OR ((NOT has_external_role(auth.uid())) AND (
        has_any_permission(auth.uid(), ARRAY['supervisory_spine.view'::text, 'prudential_supervision.view'::text, 'aml_supervision.view'::text])
        OR (has_permission(auth.uid(), 'market_conduct'::text, 'view'::text)
          AND regulatory_scope_allows(auth.uid(), 'market_conduct'::text, 'view'::text, regulator_id, sector_id, NULL::uuid, NULL::uuid, auth.uid()))))
);
DROP FUNCTION IF EXISTS public.supervisory_plan_scope_permits(_uid uuid, _entity_ids uuid[], _regulator_id uuid);
DROP TABLE IF EXISTS public.supervisory_plan_change;
DROP INDEX IF EXISTS public.supervisory_plan_item_entity_idx;
DROP INDEX IF EXISTS public.supervisory_plan_item_owner_idx;
DROP INDEX IF EXISTS public.supervisory_plan_item_examination_idx;
-- The added columns hold plan data; dropping them loses it. Kept commented so the undo is a deliberate decision.
-- ALTER TABLE public.supervisory_plan_item DROP COLUMN IF EXISTS entity_id, DROP COLUMN IF EXISTS priority, DROP COLUMN IF EXISTS planned_days,
--   DROP COLUMN IF EXISTS engagement_type, DROP COLUMN IF EXISTS examination_id, DROP COLUMN IF EXISTS original_due_date, DROP COLUMN IF EXISTS completion_note;
-- ALTER TABLE public.supervisory_plan DROP COLUMN IF EXISTS risk_basis, DROP COLUMN IF EXISTS resource_days;
