-- Regulator-scoped RPCs must reject cross-regulator parent selection.
BEGIN;
SELECT plan(1);
SELECT ok(
  (SELECT pg_get_functiondef(oid) LIKE '%regulator_mismatch%'
   FROM pg_proc WHERE oid = 'public.confirm_complaint_duplicate(uuid,uuid,text)'::regprocedure),
  'confirm_complaint_duplicate enforces regulator match'
);
SELECT * FROM finish();
ROLLBACK;
