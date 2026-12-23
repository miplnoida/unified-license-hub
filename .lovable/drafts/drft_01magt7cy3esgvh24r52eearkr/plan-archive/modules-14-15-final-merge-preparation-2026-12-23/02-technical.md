## Technical details

- New migration via the migration tool: `m15_complaint_children_follow_complaint_scope`.
  - `AS RESTRICTIVE FOR SELECT` policies of the form `EXISTS (SELECT 1 FROM public.complaints c WHERE c.id = <table>.complaint_id)`, matching the pattern 0288 used; two-hop tables join through `complaint_rfis`, `complaint_rfi_items`, `complaint_representations`, `complaint_allegations`, `complaint_evidence`.
  - Restrictive `FOR ALL`/write counterparts on `complaint_intake_details`, `complaint_parties`, `complaint_respondents`, `complaint_contact_preferences`, `complaint_jurisdiction_assessments`, `complaint_vulnerability_assessments`.
  - Entity paths (`crep_entity_read`, `Entity read own complaint rfis`, `is_complaint_rfi_entity_user`) are checked first against the `complaints` read rules; if an institution user cannot read the parent complaint row, the restrictive rule gets an explicit institution branch using the same existing predicate rather than widening `complaints`.
  - `complaint_read_within_portfolio`: when no applicable portfolio exists, require `user_has_regulator_authority(_uid, 'complaint_management', 'view', _regulator_id)` (or the equivalent existing helper once its definition is read), with `view_all` and super admin exempt. `staff_portfolio_allows` itself is untouched.
  - SECURITY DEFINER `complaint_*` functions (94 exist) are scanned for those returning child rows without a complaint read check.
- Refresh: follow the draft migration-history repair procedure (renumber idx/tag/snapshot, `when` greater than main's newest, `prevId` chain, `drizzle-kit check`).
- Add one rule line to `drizzle/AGENTS.md` for the child-record scope rule.
- No changes to edge functions, other modules, or example data beyond what exists.
