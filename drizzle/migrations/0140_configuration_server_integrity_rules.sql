-- D-ISO-23: workflow and step names were only checked by the screen.
ALTER TABLE public.approval_workflows
  ADD CONSTRAINT approval_workflows_name_not_blank CHECK (btrim(name) <> '');
ALTER TABLE public.approval_steps
  ADD CONSTRAINT approval_steps_name_not_blank CHECK (btrim(name) <> '');

-- D-ISO-17: fee name, amount and duplicate rules were only checked by the screen.
ALTER TABLE public.fee_configurations
  ADD CONSTRAINT fee_configurations_name_not_blank CHECK (btrim(name) <> '');
ALTER TABLE public.fee_configurations
  ADD CONSTRAINT fee_configurations_amount_not_negative CHECK (amount >= 0);

CREATE UNIQUE INDEX fee_configurations_unique_active_scope_type
  ON public.fee_configurations (
    COALESCE(regulator_id::text, '__none__'),
    COALESCE(sector_id::text, '__none__'),
    COALESCE(sub_sector_id::text, '__none__'),
    COALESCE(category_id::text, '__none__'),
    COALESCE(service_id::text, '__none__'),
    COALESCE(form_id::text, '__none__'),
    fee_type)
  WHERE is_active;