## Technical details

**Starting point:** `942826a22`, clean tree. Draft entries `0324`–`0361`. App main `6f1090525`, entries through `0330_countries_read_active_only`; common ancestor `f71c681a0`.

**Returns assignment (new migration)**
- `returns_assign_filing` currently tests `module_entity_in_scope`; review, correction and approval test `regulatory_scope_allows` with the role's grants. A role scoped `assigned` passes the first and fails the second without `user_has_entity_assignment`.
- The assignee must be internal staff and pass `regulatory_scope_allows` for `returns_management` `review` or `approve` on the filing's institution. The caller's check is unchanged. Unassigning stays allowed.
- A scoped reader supplies the eligible officers to `FilingDetail.tsx`.
- `regulatory_scope_allows` itself is unchanged, so AML/CFT and other modules are unaffected.
- Assertions are added to `supabase/tests/regulatory/returns_regulator_boundary.sql`. The previous definition is kept for rollback.

**E-04**
- `sla-escalation-sweep` is scheduled every 15 minutes through `worker_kick`. The check calls the same function with the worker credential on a new stage instance, with no direct call to `dispatch-notification-event`. A second run proves no duplicate.

**Combination**
- Conflicts from a read-only trial merge: journal, snapshots `0324`–`0330`, `types.ts`, `ApplicationQueue.tsx`, `drizzle/AGENTS.md`, `roadmap.md`.
- Defined on both sides: `perform_final_workflow_approval` (draft `0327`, app `0324`/`0325`) and `license_adverse_matter_case` (draft `0341`, app `0327`). One added migration keeps the app's post-licence and suspension rules plus the draft's responsibility and regulator checks.
- `license_actions`: the app's narrower read rule and server-only writes are kept alongside the draft's restrictive regulator rule. The app's `license_lifecycle_step` and `license_representation_documents` are checked against the draft's institution scope.
- `ApplicationQueue.tsx`: keep the app's permission-based assignment control and case refresh together with the draft's responsibility notices.
- `drafts--refresh` runs after the turn. App entries, SQL and snapshots stay byte-exact; draft entries are renumbered from `0331` with later timestamps. `types.ts` is regenerated, not hand-merged.

**Rehearsals**
- Upgrade and rollback are rehearsed as migrations that raise at the end, so the tool rolls everything back and records nothing. Saved earlier definitions `*-before.sql` are the rollback source.
- No second database server is started, and temporary volume records are removed afterwards.

**Real staff impact**
- A read-only script lists accounts whose responsibilities have all ended, access each would lose, open work without an eligible holder, and access gained through more than one regulator.
