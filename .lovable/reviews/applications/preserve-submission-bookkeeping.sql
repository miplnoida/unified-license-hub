-- Preserve the pre-existing trusted submission/approval path. The submit RPC
-- updates form response status after the application becomes submitted.
-- Ordinary browser saves do not set this transaction-local command context.
DO $$
DECLARE v_source text; v_old text;
BEGIN
  v_source := pg_get_functiondef('public.tg_form_responses_application_lock()'::regprocedure);
  v_old := 'IF v_uid IS NULL OR public.is_super_admin(v_uid)';
  IF strpos(v_source,v_old)=0 THEN RAISE EXCEPTION 'Form response guard changed; review required'; END IF;
  EXECUTE replace(v_source,v_old,
    'IF coalesce(current_setting(''app.workflow_mutation_context'',true),'''')=''trusted'' OR v_uid IS NULL OR public.is_super_admin(v_uid)');
END $$;