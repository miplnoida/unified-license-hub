# Batch 3 — read-only certification review

## Basis and limitations
Current source was traced without repository edits, database writes, email, mutation calls or test execution. Selected deployed function definitions and RLS policies were read with SELECT only; temporary supporting evidence is in `/tmp/cert/db_functions.txt`, `db_membership.txt`, and `db_policies.txt`. READY_FOR_QA means static readiness, not a passed browser test. No ordinary-role session was impersonated. Prior tracker results are context, not proof of current success. Skill used: cloud-database-access.

**Holds respected:** Primary User replacement (**S16 hold**), Apex memberships, automatic regulator assignment to staff, bulk intake. No changes proposed to these. Tests covering held temporal-access assertions remain BLOCKED even where ordinary non-held checks are available.

## Shared journey traces and QA recipes

### J1 — Account registration, OTP and recovery
`/register` → journey choice → `/register/account` / applicant journey. `src/pages/registration/UserAccountStep.tsx:79,96` and `src/components/registration/EmailVerificationSection.tsx:75,99` invoke `send-registration-otp` / `verify-registration-otp`; `PreLicenseeRegistration.tsx:1114` invokes `register-pre-licensee`. Verification filters unverified, non-expired records, limits attempts, checks client binding and conditionally claims the code (`verify-registration-otp/index.ts:97–158`). Account creation is a privileged server operation, not a browser insert into auth tables. Read back `otp_verifications` (purpose, expires_at, attempts, verified_at, client_binding_hash; never disclose code hashes), `profiles` (id,email,user_type,status), `registrations` (user_id,status), and auth account confirmation. Applicant: complete name/email/password fields, Send code, enter code, verify and finish the selected journey; reload, sign out and sign in. Use an owner-controlled mailbox. Expired and already-consumed codes must fail.
Recovery: `/forgot-password` → Supabase recovery email → `/reset-password`; `ResetPassword.tsx:24–59` establishes recovery session, `:69–96` validates password and invokes `complete-password-change` with auth update fallback. Enter New Password / confirmation and submit; read profiles password-change flags and auth password-change/session metadata (never password material). Route guards require a valid session and completed second factor (`RouteGuards.tsx:20–35`); sign-in errors are logged by `AuthContext.tsx:234`.

### J2 — Applicant requests existing-entity membership
`/register/entity` → `src/pages/registration/EntityIdentification.tsx` → canonical identity resolution, token-bound membership request (`useRequestMembershipByToken`) → `entity_user_memberships`. Exact match reuses the institution; role and evidence reference are entered at `:279–302`, followed by **Request access to this entity**. This is NOT the Primary User add-user request. The only evidence control here is a plain reference input, not a file upload (D2). Reviewer workspace is `/admin/entity-memberships` (confirm configured navigation before execution), `src/pages/admin/EntityMemberships.tsx`; read membership entity_id,user_id,membership_role_id,status,authority_evidence_reference,approved_by,approved_at. Because mandatory letter upload fails before approval, this journey is not certified end to end.

### J3 — Existing institution user access requests
My Institution → Access Requests (`src/components/entity/AccessRequestsPanel.tsx`) → `src/lib/entityAccessRequests.ts:42–109` → private `entity-access-requests` bucket and `entity_access_request_submit/withdraw/review/decide`. Primary Representative: **New request**, **Add user** (or Change role / Remove user), subject name/email, role, reason, authorisation letter; submit. Staff `/admin/user-access-requests` → Open → Authorisation letter → Review notes → Recommend approve/reject. A DIFFERENT scoped officer reopens → Decision notes → Approve/Reject. Handlers are connected (`UserAccessRequests.tsx` DecisionDialog). Required server grants: internal staff + `license_management.workflow_action` for review, `.approve` for decision, institution regulator coverage, no institution membership/conflict, requester/reviewer/decider distinct (`drizzle/migrations/0044_s6_entity_access_request_authority.sql:1–96`; deployed definition confirmed). SQL commands reject wrong state and blank notes. Authenticated execute is granted; anon/public revoked (`0009_entity_user_access_requests.sql:177–185`). Storage and table read policies are too broad for staff: D1.
Read back `entity_user_access_requests` reference,entity_id,request_type,status,submitted_by,reviewed_by,decided_by,resulting_membership_id,letter_path; `entity_user_access_request_events` request_id,event,actor_id; `entity_user_memberships` user_id,entity_id,membership_role_id,status,effective_from,effective_to,revoked_by. Account matching is server-side (`0065_n1_def_e4_49_access_request_account_matching.sql`); absent account yields APPROVED_PENDING_PROVISIONING, not a provisioned login. Existing-account approval reuses membership. New-account approval requires the authorised create-user workflow; do not treat pending as completed provisioning.

### J4 — Employees, Web Users, roles and scope
Ordinary internal administrator must have explicit module view/action grants and regulator coverage; do not use Super Administrator as sole evidence. `/admin/users` → **Create Employee** (create control at `UserManagement.tsx:550`), first/last name, email, at least one role, explicit regulator → create-web-user (`:377`), canonical assignment `sec_assign_user_roles` (`:272`). Profile edit saves name/avatar/regulator directly to profiles (`:324–352`) subject to profile RLS; Deactivate → **Yes, deactivate** calls toggle-user-status (`:208–230`), not a profile-only update. Role assignment requires `role_management.assign_role`. Scope/privileged-target rules are `sec_can_manage_user` (`drizzle/migrations/0038_s2_role_authority_part1_helpers.sql:91–129`) and profile policies; unscoped targets are not an excuse to auto-assign staff regulators.
`/admin/web-users` → **Add Web User** → name/email/password/institution/type → **Create User** (`ManageWebUsers.tsx:111–150,229–286`). Institution detail → **Web Users** → row menu **Edit / Deactivate / Reset Password / Delete** (`WebUsersTab.tsx:190–281,325–336`). Edit → manage-web-user; deactivate/reset → toggle-user-status; delete → manage-web-user plus explicit authorisedAction(delete). Server create/edit/status checks user_management and scoped manageable target. Delete has an additional erroneous edit gate: D3. Reset uses a server-generated unknown password and one-time setup link for real identities; no emails were sent in this review.
`/admin/roles` → create/open role → edit permission selections and record scopes → **Save** → `useRoles.ts:148` sec_save_role → validated legacy writer plus canonical sec_roles/sec_role_permissions mirror and audit. Deployed sec_save_role requires role_management.edit, transactionally mirrors by module/key and writes audit_logs. Read `sec_roles`, `sec_role_permissions`, `sec_user_roles` (status,effective_from,effective_until), legacy roles/role_permissions/user_dynamic_roles, profiles.regulator_id, and audit_logs.action/entity_id/new_value. Sign in as role-holder; compare same-regulator and foreign-regulator records and API reads, not only hidden buttons. D1 prevents certifying scope enforcement globally.

### J5 — Delegated preparation/signing and portal boundaries
`/applications/:id/continue` and `/applications/:applicationId/forms` → PortalRoute licensing can_submit/respond_rfi → external portal capability checks → application commands/RLS using external_can_access_application. `useExternalPortalAccess.ts:53–61`, `portalAccess.ts:95–121`, `PortalRoute.tsx` grant role-default submission even when dynamic submit permission is absent; deployed has_portal_capability instead calls sec_has_permission. sec_has_permission uses active sec_user_roles + sec_role_permissions, not entity_membership_roles. A membership title alone is therefore not a signing grant. D4 is a confirmed client/server disagreement; use separate explicit preparer/signatory role grants for QA, never infer authority from a label.
Pre-licensee: `/entity/returns`, `/entity/supervisory-actions`, `/entity/complaint-rfis` → PortalRoute/LicensedInstitutionRoute → **Available to licensed institutions**. Licensed Primary AND Secondary users pass the identity gate; row-level entitlements still decide records. This does not certify held ended/expired/future-dated membership behaviour.

### J6 — Obligations and F&P workspace
Primary/Secondary `/entity/returns` → EntityReturnsWorkspace → obligation/filing hooks and canonical server commands; select an assigned obligation period → filing workspace → save/submit with capability and RLS checks. My Institution → key persons is not evidence that an individual F&P invitation exists or can be answered. `/fpa/*` is an internal fit-and-proper module route, not a public institution response screen. Prior QA institution had no applicable obligation or individual assessment request. Owner must provide a configured obligation period plus an issued individual F&P invitation and its intended respondent; this read-only review does not create them. Read applicable obligation-period/filing and invitation/assessment identifiers, respondent, status, due date, and response linkage once fixture identifiers are supplied. No AML/CFT assessment code was reviewed.

### J7 — Case response
Primary/Secondary `/entity/supervisory-actions` → `MySupervisoryActions.tsx:62–76` **Respond**, **Your response**, **Submit response** → `usePrudentialActionLifecycle.ts:174–190` → submit_prudential_action_response. Authenticated execute only; deployed server checks entity association, not closed, narrative >=5 chars, and evidence_required. Inserts prudential_action_responses and event; sets awaiting_review and returns response_id. Read `prudential_actions` id,entity_id,evidence_required,status,review_status; `prudential_action_responses` id,action_id,narrative,evidence_document_ids,submitted_by; `prudential_action_events` metadata.response_id. Evidence-required actions cannot be answered through this screen: D5. Generic supervisory action response is not proof of every examination/enforcement representation type; owner must identify the case-specific fixture for further QA.

### J8 — Signed-out public register (additional requested coverage)
`/registry/entities` search legal/trading name → **Search**, **View**, **Previous/Next**, failure **Try again** all have handlers (`PublicEntityRegister.tsx:37–140`). View → `/registry/entities/:slug` → PublicEntityDetail. `useWaveB.ts:522–548` calls public_entity_register_search / public_entity_register_detail_public. Deployed SECURITY DEFINER functions filter active publication policy, unmerged entity and required authorised licence; public detail wrapper whitelists public fields and strips licence conditions/internal IDs. No sign-in wrapper is required by these public screens. Read `licensees` public_slug,publication_policy_id,merged_into_entity_id; organizations legal_name/display_name; registry_publication_policies publish_*; entity_licenses and licenses status/validity. Check signed out with a published fixture and an unpublished slug. No open public-register test ID is present in the two supplied lists; this is supplemental, not an invented test or runtime pass.

## Per-test decisions

### T02-01-C — READY_FOR_QA

**Trace / QA instructions:** J1 above (screen → handler/hook → server → persistence/authority).

Applicant with an owner-controlled mailbox: complete the registration fields, Send code, verify code and finish registration; reload, sign out/in, then inspect canonical profile/registration and OTP verified_at/expiry. Repeat with expired/consumed code and confirm refusal. No confirmed end-to-end defect found in this dedicated OTP path; no email was actually sent.

### T02-02-A — DEFECT

**Trace / QA instructions:** J2, J3 above (screen → handler/hook → server → persistence/authority).

D2: applicant connection screen cannot upload the required authorisation letter. D1 also affects the staff access-request queue scope. Follow J2 for the applicant path, not the existing-Primary-only submit RPC.

### T02-02-B — DEFECT

**Trace / QA instructions:** J2, J3 above (screen → handler/hook → server → persistence/authority).

D2: applicant connection screen cannot upload the required authorisation letter. D1 also affects the staff access-request queue scope. Follow J2 for the applicant path, not the existing-Primary-only submit RPC.

### T02-02-C — DEFECT

**Trace / QA instructions:** J2, J3 above (screen → handler/hook → server → persistence/authority).

D2: applicant connection screen cannot upload the required authorisation letter. D1 also affects the staff access-request queue scope. Follow J2 for the applicant path, not the existing-Primary-only submit RPC.

### T02-03-A — BLOCKED

**Trace / QA instructions:** J3 above (screen → handler/hook → server → persistence/authority).

**S16 hold — Primary User replacement.** Do not execute transfer/provision-successor/revoke-old-authority checks or propose a replacement change. Source contains replacement containment and historical routines; deployment of a file labelled NOT APPLIED must never be assumed.

### T02-03-B — BLOCKED

**Trace / QA instructions:** J3 above (screen → handler/hook → server → persistence/authority).

**S16 hold — Primary User replacement.** Do not execute transfer/provision-successor/revoke-old-authority checks or propose a replacement change. Source contains replacement containment and historical routines; deployment of a file labelled NOT APPLIED must never be assumed.

### T02-03-C — BLOCKED

**Trace / QA instructions:** J3 above (screen → handler/hook → server → persistence/authority).

**S16 hold — Primary User replacement.** Do not execute transfer/provision-successor/revoke-old-authority checks or propose a replacement change. Source contains replacement containment and historical routines; deployment of a file labelled NOT APPLIED must never be assumed.

### T02-04-A — DEFECT

**Trace / QA instructions:** J3, J5 above (screen → handler/hook → server → persistence/authority).

D4: preparer/signatory capability revocation is not consistently represented in client checks; membership role is not the server signing authority. D1 additionally prevents scoped staff read certification. Add/change/remove handlers exist, but that is not proof that only granted capabilities work.

### T02-04-B — DEFECT

**Trace / QA instructions:** J3, J5 above (screen → handler/hook → server → persistence/authority).

D4: preparer/signatory capability revocation is not consistently represented in client checks; membership role is not the server signing authority. D1 additionally prevents scoped staff read certification. Add/change/remove handlers exist, but that is not proof that only granted capabilities work.

### T02-04-C — DEFECT

**Trace / QA instructions:** J3, J5 above (screen → handler/hook → server → persistence/authority).

D4: preparer/signatory capability revocation is not consistently represented in client checks; membership role is not the server signing authority. D1 additionally prevents scoped staff read certification. Add/change/remove handlers exist, but that is not proof that only granted capabilities work.

### T02-05-C — DEFECT

**Trace / QA instructions:** J4 above (screen → handler/hook → server → persistence/authority).

D1 confirms a scope-enforcement failure in the connected staff queue; D3 confirms ordinary-role Web User delete mismatch. Role/permission save itself has a transactional canonical mirror, but global UI/API scope expectation fails. Employee create/edit/deactivate and Web User create/edit/reset traces are in J4; no automatic regulator assignment change is proposed.

### T02-06-B — READY_FOR_QA

**Trace / QA instructions:** J1, J4 above (screen → handler/hook → server → persistence/authority).

No additional confirmed defect in the dedicated recovery/session/deactivate flow. Applicant or ordinary scoped user-management editor: sign out, open protected route, attempt wrong/empty credentials, use an expired recovery link, then a valid owner-controlled recovery link; enter new password and confirmation; submit, reload, sign out/in. For deactivation use row Deactivate and confirm, then verify the former user cannot sign in/use protected operations. Read profiles.status, password-change flags, auth ban/session metadata and security-event/audit rows. This readiness does not include the separate profile-status edit suspicion S2.

### T02-06-C — READY_FOR_QA

**Trace / QA instructions:** J1, J4 above (screen → handler/hook → server → persistence/authority).

No additional confirmed defect in the dedicated recovery/session/deactivate flow. Applicant or ordinary scoped user-management editor: sign out, open protected route, attempt wrong/empty credentials, use an expired recovery link, then a valid owner-controlled recovery link; enter new password and confirmation; submit, reload, sign out/in. For deactivation use row Deactivate and confirm, then verify the former user cannot sign in/use protected operations. Read profiles.status, password-change flags, auth ban/session metadata and security-event/audit rows. This readiness does not include the separate profile-status edit suspicion S2.

### T07-03-A — DEFECT

**Trace / QA instructions:** J3 above (screen → handler/hook → server → persistence/authority).

D1: staff queue/read access is not scoped even though review/decision mutations are scoped. Maker-checker is correctly enforced server-side. Existing-account approval and new-account pending provisioning are distinct; QA must use separate scoped reviewer/decider and finish new-account provisioning through an authorised administrator, not call pending approval success.

### T07-03-B — BLOCKED

**Trace / QA instructions:** J3, J5 above (screen → handler/hook → server → persistence/authority).

**S16 hold** covers the outstanding ended/expired/future-dated institution-access assertions recorded in these cases. Non-held cross-entity and pre-licensee checks have routes/server checks; D1 is independently confirmed for staff read scope. Do not clear the held assertion by testing only a currently active Primary User.

### T07-03-C — DEFECT

**Trace / QA instructions:** J3 above (screen → handler/hook → server → persistence/authority).

D1: staff queue/read access is not scoped even though review/decision mutations are scoped. Maker-checker is correctly enforced server-side. Existing-account approval and new-account pending provisioning are distinct; QA must use separate scoped reviewer/decider and finish new-account provisioning through an authorised administrator, not call pending approval success.

### T07-04-A — DEFECT

**Trace / QA instructions:** J5 above (screen → handler/hook → server → persistence/authority).

D4: explicit dynamic submit denial is overridden by a client role default while server capability check denies. Draft/save does not prove signing authority. Exercise as separate preparer and signatory and read sec_user_roles/sec_role_permissions plus application submit status/actor and audit.

### T07-04-B — DEFECT

**Trace / QA instructions:** J5 above (screen → handler/hook → server → persistence/authority).

D4: explicit dynamic submit denial is overridden by a client role default while server capability check denies. Draft/save does not prove signing authority. Exercise as separate preparer and signatory and read sec_user_roles/sec_role_permissions plus application submit status/actor and audit.

### T07-04-C — DEFECT

**Trace / QA instructions:** J5 above (screen → handler/hook → server → persistence/authority).

D4: explicit dynamic submit denial is overridden by a client role default while server capability check denies. Draft/save does not prove signing authority. Exercise as separate preparer and signatory and read sec_user_roles/sec_role_permissions plus application submit status/actor and audit.

### T07-05-A — BLOCKED

**Trace / QA instructions:** J6 above (screen → handler/hook → server → persistence/authority).

Owner-provided fixtures required: applicable issued obligation/filing period and individual F&P request/invitation, respondent account and expected due date. Empty pages cannot prove task visibility, invalid-response refusal, or response persistence. No missing functionality is asserted solely from lack of fixtures; J6 records the traced screen boundary and the part not certifiable without identifiers.

### T07-05-B — BLOCKED

**Trace / QA instructions:** J6 above (screen → handler/hook → server → persistence/authority).

Owner-provided fixtures required: applicable issued obligation/filing period and individual F&P request/invitation, respondent account and expected due date. Empty pages cannot prove task visibility, invalid-response refusal, or response persistence. No missing functionality is asserted solely from lack of fixtures; J6 records the traced screen boundary and the part not certifiable without identifiers.

### T07-05-C — BLOCKED

**Trace / QA instructions:** J6 above (screen → handler/hook → server → persistence/authority).

Owner-provided fixtures required: applicable issued obligation/filing period and individual F&P request/invitation, respondent account and expected due date. Empty pages cannot prove task visibility, invalid-response refusal, or response persistence. No missing functionality is asserted solely from lack of fixtures; J6 records the traced screen boundary and the part not certifiable without identifiers.

### T07-06-A — DEFECT

**Trace / QA instructions:** J7 above (screen → handler/hook → server → persistence/authority).

D5: evidence-required supervisory requests always fail from the current response form because it has no evidence selector and submits no document IDs. Server negative checks exist and correctly refuse missing evidence; the user cannot retry with valid required evidence. Read response/case/event linkage and receipt ID after repair; do not infer examination/enforcement coverage from a generic empty list.

### T07-06-B — DEFECT

**Trace / QA instructions:** J7 above (screen → handler/hook → server → persistence/authority).

D5: evidence-required supervisory requests always fail from the current response form because it has no evidence selector and submits no document IDs. Server negative checks exist and correctly refuse missing evidence; the user cannot retry with valid required evidence. Read response/case/event linkage and receipt ID after repair; do not infer examination/enforcement coverage from a generic empty list.

### T07-06-C — DEFECT

**Trace / QA instructions:** J7 above (screen → handler/hook → server → persistence/authority).

D5: evidence-required supervisory requests always fail from the current response form because it has no evidence selector and submits no document IDs. Server negative checks exist and correctly refuse missing evidence; the user cannot retry with valid required evidence. Read response/case/event linkage and receipt ID after repair; do not infer examination/enforcement coverage from a generic empty list.

### T07-07-B — BLOCKED

**Trace / QA instructions:** J3, J5 above (screen → handler/hook → server → persistence/authority).

**S16 hold** covers the outstanding ended/expired/future-dated institution-access assertions recorded in these cases. Non-held cross-entity and pre-licensee checks have routes/server checks; D1 is independently confirmed for staff read scope. Do not clear the held assertion by testing only a currently active Primary User.

## Defects to fix (ordered by impact)

### D1 — High: staff can read every institution's user-access requests and letters
**Affected:** T02-02-A/B/C, T02-04-A/B/C, T02-05-C, T07-03-A/C; non-held staff-scope portion of T07-03-B/T07-07-B.
**Location:** `drizzle/migrations/0009_entity_user_access_requests.sql:47–58`; `src/lib/entityAccessRequests.ts:58–63` lists all requests without an entity filter for staff queue. Deployed pg_policies confirms the same unconditional is_internal_staff OR branch on request SELECT; events inherit it. Letter SELECT similarly permits every staff account in the source policy.
**Root cause:** command authority was tightened but read RLS retained blanket staff access; no module-view permission or regulator coverage is required. UI guard is not API protection.
**Smallest safe fix sketch:** replace staff read branch on request/event/storage policies with `is_super_admin(auth.uid()) OR (is_internal_staff(auth.uid()) AND has_permission(auth.uid(),'license_management','view') AND sec_actor_covers_entity(auth.uid(), entity_id))`; preserve the existing institution-member branch. Events must resolve the parent entity and use the same predicate. Storage must resolve the institution from the folder safely; inspect the checked-file authorizer as well before declaring attachments fixed. No change to membership validity/Primary replacement. Add ordinary-role cross-regulator SELECT regressions.

### D2 — High: applicant cannot upload the authorization letter required by F02-02
**Location:** `src/pages/registration/EntityIdentification.tsx:279–302` (evidence is an optional text Input); existing-member upload is separately `src/lib/entityAccessRequests.ts:42–49` and storage policy `0009_entity_user_access_requests.sql:54–58` requires an existing approved membership.
**Root cause:** existing-entity onboarding collects only an evidence reference. Applicant cannot use the Primary-only access-request service to work around this; its authorisation correctly rejects non-members.
**Smallest safe fix sketch:** add a required authorisation File field to the existing-entity connection flow; upload via an applicant-owned private onboarding evidence path, then pass the stored reference to the token-bound membership command. Server validates authenticated uploader ownership, object existence, allowed size/type and target-token binding before inserting REQUESTED membership. Reviewer gets access only through scoped membership review. Do NOT relax the existing-member bucket policy or let applicants self-approve. Exact RPC signature must be agreed against the deployed onboarding command before implementing; this is a concrete flow change, not a one-line Input replacement.

### D5 — High functional impact: evidence-required supervisory response cannot be submitted
**Location:** `src/pages/entity/MySupervisoryActions.tsx:62–76`, specifically `submit.mutate({ action_id: a.id, narrative }, ...)`; `src/hooks/usePrudentialActionLifecycle.ts:174–181` defaults omitted IDs to `[]`; `supabase/migrations/20260807132733_a9ddab05-eb4a-46cd-93b9-aab61d128f30.sql:188–242` enforces evidence required (deployed confirmed).
**Root cause:** form shows Evidence required but offers only narrative; every otherwise-valid required-evidence attempt receives EVIDENCE_REQUIRED.
**Smallest safe fix sketch:** use the existing authorised entity-document upload/selector, retain selected IDs in component state, require at least one when a.evidence_required, and change mutation argument to `{ action_id: a.id, narrative, document_ids: selectedDocumentIds }`. Reset selection when changing/closing action. Server must verify every supplied document belongs to the responding entity/case and is readable by actor; do not merely accept arbitrary UUIDs. Keep narrative/closed/entity checks. Show the returned response_id as the receipt and expose saved evidence for read-back. Do not remove the evidence requirement to make submission pass.

### D3 — Medium: Delete requires an unrelated edit grant
**Location:** `supabase/functions/manage-web-user/index.ts:18` unconditionally calls `requireUserPermission(req,"user_management","edit")`; `:46` parses action later. `src/components/entity-detail/WebUsersTab.tsx:270–276` explicitly authorises delete; deployed sec_can_manage_user chooses delete for operation delete.
**Root cause:** delete-only ordinary administrators pass the intended delete permission and scoped target check but cannot reach it because of the initial edit gate. Super Administrator masks this.
**Exact replacement sketch:** parse and validate the JSON body once before the gate, then `const __authzGate = await requireUserPermission(req, "user_management", action === "delete" ? "delete" : "edit"); if (!__authzGate.ok) return __authzGate.response;`; remove the second body parse at line 46 and reuse action/user_id/updates. Retain second-factor, caller and sec_can_manage_user checks, primary-user protection, idempotent delete authorisation. No automatic implication that delete grants edit. Regression: delete-only scoped actor succeeds on eligible target; edit-only actor cannot delete.

### D4 — Medium: portal submit UI overrides explicit dynamic permission denial
**Location:** `src/hooks/useExternalPortalAccess.ts:53–61`; `src/lib/portalAccess.ts:95–121` gives Secondary and Primary identical defaults including submission; `src/components/auth/PortalRoute.tsx` grantedByRole OR grantedByDynamic branch. Server `supabase/migrations/20260820012251_b49086ce-e13a-4a98-a9fa-4c28f1366fb2.sql:87–129` (deployed confirmed) instead delegates has_portal_capability to sec_has_permission.
**Root cause:** legacy role-default capability and canonical explicit permissions are two different authorities. A Secondary preparer denied submit is still offered client submission; server refuses. This is a confirmed client/server mismatch, NOT a proven server privilege escalation.
**Smallest safe fix sketch:** for action authority, remove role-default OR fallbacks and no-dynamic-role allow bypass; load canonical permission readiness and use the same server capability result as submit commands, scoped by entity where relevant. Keep read-only portal identity routing separate. For useExternalPortalAccess, return explicit permission result while loading fails closed; do not re-enable a missing submit grant from user.role. Apply the same rule to PortalRoute's non-read-only branch. Preserve membership/record RLS and do not alter S16-held validity rules. Verify preparer save allowed / submit absent, signatory submit allowed, explicit revocation effective after reload.

**Impact ordering clarification:** remediate D1 first, then D2 and D5 (blocked business journeys), then D3 and D4. IDs are stable references, not severity ranks.

## SUSPECT — not counted as confirmed defects
- **S1:** submit_prudential_action_response checks non-empty document IDs but the inspected body does not validate document ownership; foreign-document linkage needs schema/trigger/authorizer tracing before calling it a confirmed exposure. Repair sketch in D5 explicitly preserves that required boundary.
- **S2:** WebUsersTab Edit can set status and manage-web-user writes profiles.status only (`manage-web-user/index.ts:70–77`), unlike toggle-user-status's auth ban path. Auth/profile-trigger enforcement must be verified before claiming an inactive account can still authenticate. Use dedicated Deactivate for certification; do not conflate visual status with a revoked auth session.
- **S3:** Some Web Users button data-rbac labels use license_management.edit whereas the invoked endpoint requires user_management.edit. Need full shared Button/row-action permission mapping trace to establish whether this is an additional blocked ordinary-role journey; labels alone do not prove enforcement.
- **S4:** Exact applicant membership-review route and all onboarding RPC grants were not independently checked against deployed route metadata/functions. D2 is confirmed at the input/upload boundary; the rest of that journey is not labelled READY.

## Coverage honesty
No browser click journey was executed and no tests were run. Every supplied ID has a disposition, with shared trace references to avoid repeating code. Blocked F&P cases are not a claim that the full F&P response chain was verified: task-specific records and owner respondent details are still needed. Public register was statically traced as requested, but no current signed-out HTTP/browser assertion or publication-fixture comparison was performed. Holds remain in place. Earlier DEF-E3-80/51 provisioning limitations are not restated as new code defects; the tracker records later successful first-Primary provisioning.

## Counts

READY_FOR_QA: 3, DEFECT: 15, BLOCKED: 8. Total open IDs: 26. Unique confirmed defects: 5. SUSPECT: 4.
