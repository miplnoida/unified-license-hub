# Batch 4 — read-only code certification

## Scope and evidence
Reviewed all 28 open IDs from the two supplied case lists. This is static code plus deployed catalog/function/RLS/grant inspection, not browser execution. No emails, OTPs, uploads, mutations, edge invocations or test suite were run. Project files unchanged. AML/CFT assessment implementation was not reviewed or changed. Selected skill: **cloud-database-access** (catalog SELECT only). Deployed definitions are captured under `/tmp/cert/commands.sql`, `/tmp/cert/readmodels.sql`, and `/tmp/cert/policies.txt`.

READY_FOR_QA means the inspected path can be handed to QA, not that the scenario passed. Exact field labels can be configurable; use the configured registration form and workflow actions. Route aliases for registration review should be opened from the staff Registration review list.

## T03-01-B — DEFECT

- **Screen / clicks:** `/register/applicant → /admin registration review detail`. Applicant: select Sector / Sub-sector / Category; enter entity, address and primary-user fields; Send code, enter OTP, Verify; upload required evidence; accept declarations/terms; Submit. Staff: open registration and its WorkflowPanel, Approve or Reject with comments.

- **Role / authority:** Applicant; registration_management view/workflow_action plus configured workflow step authority.

- **Trace:** PreLicenseeRegistration/useRegistrationForm → send-registration-otp / verify-registration-otp → register-pre-licensee → registration_evidence_check + registrations insert + start_registration_workflow; staff WorkflowPanel → perform-registration-workflow-action → perform_registration_workflow_transition.

- **Read back:** registrations(id,user_id,status,registration_reference,email_verified,documents_metadata); profiles(id,email); workflow_instances(entity_type,entity_id,status); approval_actions(entity_type,entity_id,action_type); registration_licensing_handoffs(registration_id,application_id); licensees(id,party_id).

- **D2: HIGH — Registration read access uses legacy role names, not regulator/module scope.** `supabase/baseline/82_policies.sql:955; src/pages/admin/RegistrationReviewDetail.tsx:119`. The deployed registrations SELECT policy grants every analyst, supervisor and licensing_officer every registration, without a regulator or entity predicate. Staff detail selects the complete row. This is a confirmed server read boundary gap for the wrong-regulator actor explicitly requested in T03-01-B; no mutation exploit is claimed. **Smallest safe fix:** Replace the legacy staff SELECT policy with has_permission(auth.uid(),'registration_management','view') AND a governed sector/regulator coverage predicate (join registrations.sector_id to sectors.regulator_id and the caller's regulator assignment); retain own-user SELECT and explicit super-admin exception. Do not equate any legacy analyst role with registration access.

## T03-01-C — READY_FOR_QA

- **Screen / clicks:** `/register/applicant → /admin registration review detail`. Applicant: select Sector / Sub-sector / Category; enter entity, address and primary-user fields; Send code, enter OTP, Verify; upload required evidence; accept declarations/terms; Submit. Staff: open registration and its WorkflowPanel, Approve or Reject with comments.

- **Role / authority:** Applicant; registration_management view/workflow_action plus configured workflow step authority.

- **Trace:** PreLicenseeRegistration/useRegistrationForm → send-registration-otp / verify-registration-otp → register-pre-licensee → registration_evidence_check + registrations insert + start_registration_workflow; staff WorkflowPanel → perform-registration-workflow-action → perform_registration_workflow_transition.

- **Read back:** registrations(id,user_id,status,registration_reference,email_verified,documents_metadata); profiles(id,email); workflow_instances(entity_type,entity_id,status); approval_actions(entity_type,entity_id,action_type); registration_licensing_handoffs(registration_id,application_id); licensees(id,party_id).

- **Disposition:** No confirmed defect found in the inspected scenario path. Execute the specified journey with isolated QA fixtures; verify persisted results after reload and role handoff.

- **Provisioning timing:** register-pre-licensee creates the auth user before inserting registration, with verified OTP/evidence checks. Registration approval invokes governed licensing handoff; it is not itself final licence issuance. Read user/profile and registration-to-application handoff separately.

## T03-02-A — DEFECT

- **Screen / clicks:** `/register/entity`. Enter Legal name and identifier type/value; resolve identity; choose the returned existing-entity membership path, or submit possible match for review. There is no address search control.

- **Role / authority:** Authenticated applicant; registry resolution reviewer for ambiguous cases.

- **Trace:** EntityIdentification → useOnboardingTokens/useResolveEntity → onboarding_resolve_entity → entity_resolve_identity → opaque membership/resolution token; membership is requested against resolved entity, not a client-supplied UUID.

- **Read back:** entity_identifiers(entity_id,identifier_type_id,normalized_value); entity_resolution_cases(status,outcome); entity_match_candidates(case_id,entity_id,signals); entity_memberships(entity_id,user_id,status); entity_identity_resolution_events.

- **D5: MEDIUM — Existing entity address matching is absent.** `src/pages/registration/EntityIdentification.tsx:80; supabase/baseline/40_functions.sql (entity_resolve_identity); deployed function in /tmp/cert/readmodels.sql:493-614`. Identification accepts legal name and typed identifier, while entity_resolve_identity uses identifier, licence number and name-only candidate scores. It has no address input comparison or address candidate signal. The specified name/identifier/address matching journey is incomplete, even though identifier reuse exists. **Smallest safe fix:** Add an address search input/payload and normalized address candidate signals in entity_resolve_identity. Address must be a review signal, not sole deterministic identity. Persist the signal in entity_match_candidates.signals and keep ambiguous results in resolution review.

## T03-02-B — DEFECT

- **Screen / clicks:** `/register/entity`. Enter Legal name and identifier type/value; resolve identity; choose the returned existing-entity membership path, or submit possible match for review. There is no address search control.

- **Role / authority:** Authenticated applicant; registry resolution reviewer for ambiguous cases.

- **Trace:** EntityIdentification → useOnboardingTokens/useResolveEntity → onboarding_resolve_entity → entity_resolve_identity → opaque membership/resolution token; membership is requested against resolved entity, not a client-supplied UUID.

- **Read back:** entity_identifiers(entity_id,identifier_type_id,normalized_value); entity_resolution_cases(status,outcome); entity_match_candidates(case_id,entity_id,signals); entity_memberships(entity_id,user_id,status); entity_identity_resolution_events.

- **D5: MEDIUM — Existing entity address matching is absent.** `src/pages/registration/EntityIdentification.tsx:80; supabase/baseline/40_functions.sql (entity_resolve_identity); deployed function in /tmp/cert/readmodels.sql:493-614`. Identification accepts legal name and typed identifier, while entity_resolve_identity uses identifier, licence number and name-only candidate scores. It has no address input comparison or address candidate signal. The specified name/identifier/address matching journey is incomplete, even though identifier reuse exists. **Smallest safe fix:** Add an address search input/payload and normalized address candidate signals in entity_resolve_identity. Address must be a review signal, not sole deterministic identity. Persist the signal in entity_match_candidates.signals and keep ambiguous results in resolution review.

## T03-02-C — DEFECT

- **Screen / clicks:** `/register/entity`. Enter Legal name and identifier type/value; resolve identity; choose the returned existing-entity membership path, or submit possible match for review. There is no address search control.

- **Role / authority:** Authenticated applicant; registry resolution reviewer for ambiguous cases.

- **Trace:** EntityIdentification → useOnboardingTokens/useResolveEntity → onboarding_resolve_entity → entity_resolve_identity → opaque membership/resolution token; membership is requested against resolved entity, not a client-supplied UUID.

- **Read back:** entity_identifiers(entity_id,identifier_type_id,normalized_value); entity_resolution_cases(status,outcome); entity_match_candidates(case_id,entity_id,signals); entity_memberships(entity_id,user_id,status); entity_identity_resolution_events.

- **D5: MEDIUM — Existing entity address matching is absent.** `src/pages/registration/EntityIdentification.tsx:80; supabase/baseline/40_functions.sql (entity_resolve_identity); deployed function in /tmp/cert/readmodels.sql:493-614`. Identification accepts legal name and typed identifier, while entity_resolve_identity uses identifier, licence number and name-only candidate scores. It has no address input comparison or address candidate signal. The specified name/identifier/address matching journey is incomplete, even though identifier reuse exists. **Smallest safe fix:** Add an address search input/payload and normalized address candidate signals in entity_resolve_identity. Address must be a review signal, not sole deterministic identity. Persist the signal in entity_match_candidates.signals and keep ambiguous results in resolution review.

## T03-03-A — DEFECT

- **Screen / clicks:** `/entities/:entityId/structure (structure workspace)`. Change sets → inspect items → Submit / Recommend / Approve / Apply as state permits; no general profile/evidence proposal editor exists here.

- **Role / authority:** entity_structure propose/approve on server; screen currently uses licensee_management.edit for edit/review controls.

- **Trace:** EntityStructureHub → useChangeSetMutations → entity_change_set_transition → wb_require; apply writes canonical structural tables only.

- **Read back:** entity_change_sets(status,structure_version baseline,applied_at); entity_change_items(operation,target_table,target_record_id,proposed_value,apply_status); licensees(structure_version); canonical addresses/profile must be checked, not just APPLIED.

- **D3: HIGH — Structural apply ignores operation and silently drops profile targets.** `supabase/migrations/20260830112757_73602378-3c1c-4278-9dc9-318880ab67af.sql:319-399`. The deployed entity_change_set_transition apply loop branches only on target_table, never operation or target_record_id. Ownership/relationship/appointment items always INSERT. UPDATE/REMOVE cannot supersede/end the original. Other targets fall through without an error, yet the change set becomes APPLIED and structure_version increments. Thus profile changes can be reported applied with zero canonical writes. **Smallest safe fix:** Before any apply, validate every target/operation and reject unsupported items. For ownership UPDATE: lock the target by id AND owned_entity_id=v_cs.entity_id, close/supersede its current version and insert the replacement atomically. For REMOVE: end-date/supersede only the scoped target. Implement explicit governed profile/address targets; otherwise RAISE EXCEPTION, never mark APPLIED. Validate all items before applying any.

- **D4: HIGH — No ownership/UBO or structural change authoring journey.** `src/pages/entities/EntityStructureHub.tsx:86-99,219-251; src/hooks/useWaveB.ts:410-419; src/components/entity-detail/Entity360SectionView.tsx:50-52`. The ownership tab is a read table/tree. The change-set hook exposes transition only; entity_change_set_create has no frontend caller (only generated Supabase types). Entity360 section actions expose identity register/verify, not ownership add/edit/remove. There is no browser handler collecting an owner, direct/indirect interest, control or UBO proposal. **Smallest safe fix:** Add a guarded ownership proposal dialog to the ownership section with owner-party selector, direct/indirect, economic/voting/beneficial percentages, controller/UBO flags, dates and evidence. Call entity_change_set_create with scoped target/operation/id; submit through entity_change_set_transition. Expose edit/remove for existing rows only after D3 is fixed. Keep server 0..100 checks; do not write ownership_interests directly.

## T03-03-B — DEFECT

- **Screen / clicks:** `/entities/:entityId/structure (structure workspace)`. Change sets → inspect items → Submit / Recommend / Approve / Apply as state permits; no general profile/evidence proposal editor exists here.

- **Role / authority:** entity_structure propose/approve on server; screen currently uses licensee_management.edit for edit/review controls.

- **Trace:** EntityStructureHub → useChangeSetMutations → entity_change_set_transition → wb_require; apply writes canonical structural tables only.

- **Read back:** entity_change_sets(status,structure_version baseline,applied_at); entity_change_items(operation,target_table,target_record_id,proposed_value,apply_status); licensees(structure_version); canonical addresses/profile must be checked, not just APPLIED.

- **D3: HIGH — Structural apply ignores operation and silently drops profile targets.** `supabase/migrations/20260830112757_73602378-3c1c-4278-9dc9-318880ab67af.sql:319-399`. The deployed entity_change_set_transition apply loop branches only on target_table, never operation or target_record_id. Ownership/relationship/appointment items always INSERT. UPDATE/REMOVE cannot supersede/end the original. Other targets fall through without an error, yet the change set becomes APPLIED and structure_version increments. Thus profile changes can be reported applied with zero canonical writes. **Smallest safe fix:** Before any apply, validate every target/operation and reject unsupported items. For ownership UPDATE: lock the target by id AND owned_entity_id=v_cs.entity_id, close/supersede its current version and insert the replacement atomically. For REMOVE: end-date/supersede only the scoped target. Implement explicit governed profile/address targets; otherwise RAISE EXCEPTION, never mark APPLIED. Validate all items before applying any.

## T03-03-C — DEFECT

- **Screen / clicks:** `/entities/:entityId/structure (structure workspace)`. Change sets → inspect items → Submit / Recommend / Approve / Apply as state permits; no general profile/evidence proposal editor exists here.

- **Role / authority:** entity_structure propose/approve on server; screen currently uses licensee_management.edit for edit/review controls.

- **Trace:** EntityStructureHub → useChangeSetMutations → entity_change_set_transition → wb_require; apply writes canonical structural tables only.

- **Read back:** entity_change_sets(status,structure_version baseline,applied_at); entity_change_items(operation,target_table,target_record_id,proposed_value,apply_status); licensees(structure_version); canonical addresses/profile must be checked, not just APPLIED.

- **D3: HIGH — Structural apply ignores operation and silently drops profile targets.** `supabase/migrations/20260830112757_73602378-3c1c-4278-9dc9-318880ab67af.sql:319-399`. The deployed entity_change_set_transition apply loop branches only on target_table, never operation or target_record_id. Ownership/relationship/appointment items always INSERT. UPDATE/REMOVE cannot supersede/end the original. Other targets fall through without an error, yet the change set becomes APPLIED and structure_version increments. Thus profile changes can be reported applied with zero canonical writes. **Smallest safe fix:** Before any apply, validate every target/operation and reject unsupported items. For ownership UPDATE: lock the target by id AND owned_entity_id=v_cs.entity_id, close/supersede its current version and insert the replacement atomically. For REMOVE: end-date/supersede only the scoped target. Implement explicit governed profile/address targets; otherwise RAISE EXCEPTION, never mark APPLIED. Validate all items before applying any.

## T03-04-A — DEFECT

- **Screen / clicks:** `/fpa/individuals; /register/entity; /persons/:personPartyId`. Register individual with name, national ID/passport and email; use organisation onboarding; open canonical Person 360 and its appointments, ownership, relationships and F&P context.

- **Role / authority:** F&P create/view; internal registry entity_structure.view for canonical person network.

- **Trace:** FpaIndividuals → fp_individual_create; onboarding → canonical parties/organizations; Person360Detail → usePerson360 → person_360_overview/person_relationship_network. Canonical and F&P identities are connected by governed party-link records, not equal UUIDs.

- **Read back:** fp_individuals(id,national_id,passport_number,email); parties(id,party_type); persons(party_id); organizations(party_id); fp_individual_party_links; entity_appointments(person_party_id,entity_id); ownership_interests(owner_party_id).

- **D6: MEDIUM — Passport-only duplicate person creation is not checked.** `supabase/migrations/20260821124658_0f340f2d-1581-4797-a1ff-ddd595dde433.sql:5-55`. fp_individual_create checks duplicates only by exact national_id or email, then stores passport_number independently. Two differently named/email passport-only submissions with the same passport pass this explicit duplicate check. Typed person identity is not consistently reused. No claim is made that every identity subtype is broken. **Smallest safe fix:** Normalize identifier values by type and issuing jurisdiction; include passport in the governed duplicate lookup and unique identity constraint where the domain permits uniqueness. Return a candidate/reuse response rather than creating a second subject. Preserve distinct jurisdictions and ambiguous matches.

## T03-04-B — DEFECT

- **Screen / clicks:** `/fpa/individuals; /register/entity; /persons/:personPartyId`. Register individual with name, national ID/passport and email; use organisation onboarding; open canonical Person 360 and its appointments, ownership, relationships and F&P context.

- **Role / authority:** F&P create/view; internal registry entity_structure.view for canonical person network.

- **Trace:** FpaIndividuals → fp_individual_create; onboarding → canonical parties/organizations; Person360Detail → usePerson360 → person_360_overview/person_relationship_network. Canonical and F&P identities are connected by governed party-link records, not equal UUIDs.

- **Read back:** fp_individuals(id,national_id,passport_number,email); parties(id,party_type); persons(party_id); organizations(party_id); fp_individual_party_links; entity_appointments(person_party_id,entity_id); ownership_interests(owner_party_id).

- **D6: MEDIUM — Passport-only duplicate person creation is not checked.** `supabase/migrations/20260821124658_0f340f2d-1581-4797-a1ff-ddd595dde433.sql:5-55`. fp_individual_create checks duplicates only by exact national_id or email, then stores passport_number independently. Two differently named/email passport-only submissions with the same passport pass this explicit duplicate check. Typed person identity is not consistently reused. No claim is made that every identity subtype is broken. **Smallest safe fix:** Normalize identifier values by type and issuing jurisdiction; include passport in the governed duplicate lookup and unique identity constraint where the domain permits uniqueness. Return a candidate/reuse response rather than creating a second subject. Preserve distinct jurisdictions and ambiguous matches.

## T03-04-C — DEFECT

- **Screen / clicks:** `/fpa/individuals; /register/entity; /persons/:personPartyId`. Register individual with name, national ID/passport and email; use organisation onboarding; open canonical Person 360 and its appointments, ownership, relationships and F&P context.

- **Role / authority:** F&P create/view; internal registry entity_structure.view for canonical person network.

- **Trace:** FpaIndividuals → fp_individual_create; onboarding → canonical parties/organizations; Person360Detail → usePerson360 → person_360_overview/person_relationship_network. Canonical and F&P identities are connected by governed party-link records, not equal UUIDs.

- **Read back:** fp_individuals(id,national_id,passport_number,email); parties(id,party_type); persons(party_id); organizations(party_id); fp_individual_party_links; entity_appointments(person_party_id,entity_id); ownership_interests(owner_party_id).

- **D6: MEDIUM — Passport-only duplicate person creation is not checked.** `supabase/migrations/20260821124658_0f340f2d-1581-4797-a1ff-ddd595dde433.sql:5-55`. fp_individual_create checks duplicates only by exact national_id or email, then stores passport_number independently. Two differently named/email passport-only submissions with the same passport pass this explicit duplicate check. Typed person identity is not consistently reused. No claim is made that every identity subtype is broken. **Smallest safe fix:** Normalize identifier values by type and issuing jurisdiction; include passport in the governed duplicate lookup and unique identity constraint where the domain permits uniqueness. Return a candidate/reuse response rather than creating a second subject. Preserve distinct jurisdictions and ambiguous matches.

## T03-05-A — DEFECT

- **Screen / clicks:** `/entities/:entityId → Ownership; /entities/:entityId/structure → Ownership & Control`. Open Ownership and tree; inspect direct/indirect/controller/UBO records. Requested Add/Edit/Remove controls are absent. Review an existing change set through its lifecycle.

- **Role / authority:** entity_structure.view for reads; entity_structure.propose/approve server commands.

- **Trace:** useEntity360Section/entity360_section plus useEntityOwnership/useEntityOwnershipNetwork → governed read models; entity_change_set_transition → ownership_interests_validate.

- **Read back:** ownership_interests(owner_party_id,owned_party_id,owned_entity_id,is_direct,is_controller,is_ubo,economic_interest_percentage,voting_rights_percentage,beneficial_interest_percentage,approval_status,effective_from,effective_to,source_change_set_id); entity_change_items.

- **D4: HIGH — No ownership/UBO or structural change authoring journey.** `src/pages/entities/EntityStructureHub.tsx:86-99,219-251; src/hooks/useWaveB.ts:410-419; src/components/entity-detail/Entity360SectionView.tsx:50-52`. The ownership tab is a read table/tree. The change-set hook exposes transition only; entity_change_set_create has no frontend caller (only generated Supabase types). Entity360 section actions expose identity register/verify, not ownership add/edit/remove. There is no browser handler collecting an owner, direct/indirect interest, control or UBO proposal. **Smallest safe fix:** Add a guarded ownership proposal dialog to the ownership section with owner-party selector, direct/indirect, economic/voting/beneficial percentages, controller/UBO flags, dates and evidence. Call entity_change_set_create with scoped target/operation/id; submit through entity_change_set_transition. Expose edit/remove for existing rows only after D3 is fixed. Keep server 0..100 checks; do not write ownership_interests directly.

- **D3: HIGH — Structural apply ignores operation and silently drops profile targets.** `supabase/migrations/20260830112757_73602378-3c1c-4278-9dc9-318880ab67af.sql:319-399`. The deployed entity_change_set_transition apply loop branches only on target_table, never operation or target_record_id. Ownership/relationship/appointment items always INSERT. UPDATE/REMOVE cannot supersede/end the original. Other targets fall through without an error, yet the change set becomes APPLIED and structure_version increments. Thus profile changes can be reported applied with zero canonical writes. **Smallest safe fix:** Before any apply, validate every target/operation and reject unsupported items. For ownership UPDATE: lock the target by id AND owned_entity_id=v_cs.entity_id, close/supersede its current version and insert the replacement atomically. For REMOVE: end-date/supersede only the scoped target. Implement explicit governed profile/address targets; otherwise RAISE EXCEPTION, never mark APPLIED. Validate all items before applying any.

## T03-05-B — DEFECT

- **Screen / clicks:** `/entities/:entityId → Ownership; /entities/:entityId/structure → Ownership & Control`. Open Ownership and tree; inspect direct/indirect/controller/UBO records. Requested Add/Edit/Remove controls are absent. Review an existing change set through its lifecycle.

- **Role / authority:** entity_structure.view for reads; entity_structure.propose/approve server commands.

- **Trace:** useEntity360Section/entity360_section plus useEntityOwnership/useEntityOwnershipNetwork → governed read models; entity_change_set_transition → ownership_interests_validate.

- **Read back:** ownership_interests(owner_party_id,owned_party_id,owned_entity_id,is_direct,is_controller,is_ubo,economic_interest_percentage,voting_rights_percentage,beneficial_interest_percentage,approval_status,effective_from,effective_to,source_change_set_id); entity_change_items.

- **D3: HIGH — Structural apply ignores operation and silently drops profile targets.** `supabase/migrations/20260830112757_73602378-3c1c-4278-9dc9-318880ab67af.sql:319-399`. The deployed entity_change_set_transition apply loop branches only on target_table, never operation or target_record_id. Ownership/relationship/appointment items always INSERT. UPDATE/REMOVE cannot supersede/end the original. Other targets fall through without an error, yet the change set becomes APPLIED and structure_version increments. Thus profile changes can be reported applied with zero canonical writes. **Smallest safe fix:** Before any apply, validate every target/operation and reject unsupported items. For ownership UPDATE: lock the target by id AND owned_entity_id=v_cs.entity_id, close/supersede its current version and insert the replacement atomically. For REMOVE: end-date/supersede only the scoped target. Implement explicit governed profile/address targets; otherwise RAISE EXCEPTION, never mark APPLIED. Validate all items before applying any.

## T03-05-C — DEFECT

- **Screen / clicks:** `/entities/:entityId → Ownership; /entities/:entityId/structure → Ownership & Control`. Open Ownership and tree; inspect direct/indirect/controller/UBO records. Requested Add/Edit/Remove controls are absent. Review an existing change set through its lifecycle.

- **Role / authority:** entity_structure.view for reads; entity_structure.propose/approve server commands.

- **Trace:** useEntity360Section/entity360_section plus useEntityOwnership/useEntityOwnershipNetwork → governed read models; entity_change_set_transition → ownership_interests_validate.

- **Read back:** ownership_interests(owner_party_id,owned_party_id,owned_entity_id,is_direct,is_controller,is_ubo,economic_interest_percentage,voting_rights_percentage,beneficial_interest_percentage,approval_status,effective_from,effective_to,source_change_set_id); entity_change_items.

- **D3: HIGH — Structural apply ignores operation and silently drops profile targets.** `supabase/migrations/20260830112757_73602378-3c1c-4278-9dc9-318880ab67af.sql:319-399`. The deployed entity_change_set_transition apply loop branches only on target_table, never operation or target_record_id. Ownership/relationship/appointment items always INSERT. UPDATE/REMOVE cannot supersede/end the original. Other targets fall through without an error, yet the change set becomes APPLIED and structure_version increments. Thus profile changes can be reported applied with zero canonical writes. **Smallest safe fix:** Before any apply, validate every target/operation and reject unsupported items. For ownership UPDATE: lock the target by id AND owned_entity_id=v_cs.entity_id, close/supersede its current version and insert the replacement atomically. For REMOVE: end-date/supersede only the scoped target. Implement explicit governed profile/address targets; otherwise RAISE EXCEPTION, never mark APPLIED. Validate all items before applying any.

- **D4: HIGH — No ownership/UBO or structural change authoring journey.** `src/pages/entities/EntityStructureHub.tsx:86-99,219-251; src/hooks/useWaveB.ts:410-419; src/components/entity-detail/Entity360SectionView.tsx:50-52`. The ownership tab is a read table/tree. The change-set hook exposes transition only; entity_change_set_create has no frontend caller (only generated Supabase types). Entity360 section actions expose identity register/verify, not ownership add/edit/remove. There is no browser handler collecting an owner, direct/indirect interest, control or UBO proposal. **Smallest safe fix:** Add a guarded ownership proposal dialog to the ownership section with owner-party selector, direct/indirect, economic/voting/beneficial percentages, controller/UBO flags, dates and evidence. Call entity_change_set_create with scoped target/operation/id; submit through entity_change_set_transition. Expose edit/remove for existing rows only after D3 is fixed. Keep server 0..100 checks; do not write ownership_interests directly.

## T03-06-B — READY_FOR_QA

- **Screen / clicks:** `/entities/:entityId; /persons/:personPartyId`. Entity: Overview; each permitted sidebar section; Timeline; As at date; Refresh; Identity → Register identifier / Verify identifier. Person: appointments, ownership, relationships and permitted F&P context. Use an external applicant and an internal role without section permission to verify refusal.

- **Role / authority:** Internal staff + e360_section_allowed per domain; person network requires entity_structure.view or fit_and_proper.view; F&P branch separately gated.

- **Trace:** Entity360Detail/useEntity360 → entity360_overview/entity360_section/entity360_timeline/entity360_as_of. SECURITY DEFINER reads reject non-internal callers and deny disallowed sections. Person network validates canonical person and separately restricts branches.

- **Read back:** Read-only: entity_identifiers, entity_licenses, ownership_interests, entity_appointments, party_relationships, entity_facts, regulatory_requests, entity_change_sets; inspect id/entity_id and lifecycle/provenance fields. No negative-case mutation should appear in audit or canonical records.

- **Disposition:** No confirmed defect found in the inspected scenario path. Execute the specified journey with isolated QA fixtures; verify persisted results after reload and role handoff.

- **Section coverage:** generic section component has refresh, errors, restricted and empty states and identifier actions; dedicated addresses/reporting-currency/onboarding views are separate. Do not confuse an empty section with an authorization denial. Out-of-scope AML content is explicitly excluded from this certification.

## T05-01-A — DEFECT

- **Screen / clicks:** `/fpa/individuals/:id; /fpa/initiation; /fpa/assessments/:id`. Start assessment → choose type; on initiation choose subject; inspect assessment Entity and Role; Request Declaration after identity prerequisites.

- **Role / authority:** fit_and_proper_initiation.initiate_assessment; F&P read.

- **Trace:** fpAssessmentInitiate → fp_assessment_initiate → permission/duplicate-open-type check → fp_assessments insert + fp_audit_event. Optional role/entity values are not repaired by server. Declaration invitation is a separate governed operation.

- **Read back:** fp_assessments(id,individual_id,role_id,licensee_id,regulator_id,status); fp_individual_roles(id,individual_id,licensee_id); application F&P link via post_license_fp_overview.

- **D7: HIGH — Profile initiation loses appointment/entity linkage.** `src/pages/fpa/FpaIndividualProfile.tsx:838-842; src/pages/fpa/FpaInitiation.tsx:337-344; src/lib/fpGovernedOps.ts:29-47`. The individual profile startAssessment calls fpAssessmentInitiate with individualId and assessmentType only. The server persists optional role_id/licensee_id as NULL. The initiation screen also sets both NULL for a person with multiple current roles rather than requiring an appointment selection. An existing appointment therefore does not reliably link to its assessment. **Smallest safe fix:** Require explicit appointment selection for appointment-based assessments. Fetch selected role, verify role.individual_id matches subject and role entity matches selected entity on the server, then pass/persist roleId and licenseeId. Preserve genuinely person-only assessment types explicitly; do not infer an arbitrary latest role. Application linkage must use the governed post-licensing linkage path, not a guessed application id.

## T05-01-C — DEFECT

- **Screen / clicks:** `/fpa/individuals/:id; /fpa/initiation; /fpa/assessments/:id`. Start assessment → choose type; on initiation choose subject; inspect assessment Entity and Role; Request Declaration after identity prerequisites.

- **Role / authority:** fit_and_proper_initiation.initiate_assessment; F&P read.

- **Trace:** fpAssessmentInitiate → fp_assessment_initiate → permission/duplicate-open-type check → fp_assessments insert + fp_audit_event. Optional role/entity values are not repaired by server. Declaration invitation is a separate governed operation.

- **Read back:** fp_assessments(id,individual_id,role_id,licensee_id,regulator_id,status); fp_individual_roles(id,individual_id,licensee_id); application F&P link via post_license_fp_overview.

- **D7: HIGH — Profile initiation loses appointment/entity linkage.** `src/pages/fpa/FpaIndividualProfile.tsx:838-842; src/pages/fpa/FpaInitiation.tsx:337-344; src/lib/fpGovernedOps.ts:29-47`. The individual profile startAssessment calls fpAssessmentInitiate with individualId and assessmentType only. The server persists optional role_id/licensee_id as NULL. The initiation screen also sets both NULL for a person with multiple current roles rather than requiring an appointment selection. An existing appointment therefore does not reliably link to its assessment. **Smallest safe fix:** Require explicit appointment selection for appointment-based assessments. Fetch selected role, verify role.individual_id matches subject and role entity matches selected entity on the server, then pass/persist roleId and licenseeId. Preserve genuinely person-only assessment types explicitly; do not infer an arbitrary latest role. Application linkage must use the governed post-licensing linkage path, not a guessed application id.

## T05-03-A — READY_FOR_QA

- **Screen / clicks:** `/fpa/individuals/:id → Screening; /fpa/manual-tasks/:findingId`. Run screening; open finding in analyst task; attach evidence / URL and save analyst note; disposition with rationale; reload assessment Findings and Screening.

- **Role / authority:** fit_and_proper_screening record_adverse_findings; screening run permission; appropriate evidence access.

- **Trace:** FpScreeningPanel → fp-screening-run; finding actions → fpFindingDisposition/fpFindingSetEvidence → SECURITY DEFINER fp_finding_disposition/fp_finding_set_evidence, enforced permission, minimum 10-character disposition reason and transactional audit.

- **Read back:** fp_screening_runs(id,assessment_id,status,total_checks,total_hits); fp_findings(id,assessment_id,resolution_status,resolution_reason,evidence_urls,resolved_by,resolved_at); compliance_audit_log context for assessment/finding.

- **Disposition:** No confirmed defect found in the inspected scenario path. Execute the specified journey with isolated QA fixtures; verify persisted results after reload and role handoff.

## T05-03-B — DEFECT

- **Screen / clicks:** `/fpa/individuals/:id → Screening; /fpa/manual-tasks/:findingId`. Run screening; open finding in analyst task; attach evidence / URL and save analyst note; disposition with rationale; reload assessment Findings and Screening.

- **Role / authority:** fit_and_proper_screening record_adverse_findings; screening run permission; appropriate evidence access.

- **Trace:** FpScreeningPanel → fp-screening-run; finding actions → fpFindingDisposition/fpFindingSetEvidence → SECURITY DEFINER fp_finding_disposition/fp_finding_set_evidence, enforced permission, minimum 10-character disposition reason and transactional audit.

- **Read back:** fp_screening_runs(id,assessment_id,status,total_checks,total_hits); fp_findings(id,assessment_id,resolution_status,resolution_reason,evidence_urls,resolved_by,resolved_at); compliance_audit_log context for assessment/finding.

- **D1: HIGH — F&P condition and assessment direct-write bypass.** `supabase/baseline/82_policies.sql:572,594; supabase/migrations/20260721134624_580a5cde-b8ea-400d-b7cc-c17fb4301b1d.sql:238`. Deployed authenticated grants still include INSERT/UPDATE/DELETE on fp_conditions and fp_assessments. The permissive condition ALL policy accepts generic fit_and_proper.edit/workflow_action, bypassing fp_condition_set_status approval permission and accepted-evidence check. fp_condition_lifecycle checks waiver/breach text, but does not check accepted evidence or approval permission. This contradicts fpGovernedOps.ts claim that canonical direct DML is revoked. Assessment UPDATE similarly bypasses the governed command audit. **Smallest safe fix:** Add a migration: REVOKE INSERT, UPDATE, DELETE ON public.fp_conditions, public.fp_assessments FROM authenticated; keep SELECT and explicitly grant EXECUTE only on governed operations. Review all callers before rollout; retain service_role grants. Test a generic editor attempting direct status=satisfied without accepted evidence; it must fail.

- D1 affects this exception case through direct assessment edits that bypass the audited state command; it does not assert that the finding disposition reason guard is absent.

## T05-03-C — READY_FOR_QA

- **Screen / clicks:** `/fpa/individuals/:id → Screening; /fpa/manual-tasks/:findingId`. Run screening; open finding in analyst task; attach evidence / URL and save analyst note; disposition with rationale; reload assessment Findings and Screening.

- **Role / authority:** fit_and_proper_screening record_adverse_findings; screening run permission; appropriate evidence access.

- **Trace:** FpScreeningPanel → fp-screening-run; finding actions → fpFindingDisposition/fpFindingSetEvidence → SECURITY DEFINER fp_finding_disposition/fp_finding_set_evidence, enforced permission, minimum 10-character disposition reason and transactional audit.

- **Read back:** fp_screening_runs(id,assessment_id,status,total_checks,total_hits); fp_findings(id,assessment_id,resolution_status,resolution_reason,evidence_urls,resolved_by,resolved_at); compliance_audit_log context for assessment/finding.

- **Disposition:** No confirmed defect found in the inspected scenario path. Execute the specified journey with isolated QA fixtures; verify persisted results after reload and role handoff.

## T05-04-A — READY_FOR_QA

- **Screen / clicks:** `/fpa/assessments/:id → Committee; /fpa/committee; individual → Determinations`. Committee → select committee → Assign; Current status → Refer to committee with rationale; committee member records vote/recusal; Determinations → Record determination with outcome and rationale, effective dates; authorized override requires documented reason.

- **Role / authority:** fit_and_proper.workflow_action; fit_and_proper_committee permissions + committee membership; fit_and_proper_determinations.approve; override_committee only for override.

- **Trace:** Workspace assignCommittee → fp_assessment_assign_committee; status → fp_assessment_set_status + fp_check_assessment_transition; votes → fp_committee_cast_vote; decision → fp_determination_record + fp_check_determination_finalize + coordination gate + audit.

- **Read back:** fp_assessments(status,committee_id); fp_committee_members(user_id,is_active,vote_weight); fp_committee_votes(assessment_id,member_id,vote,justification); fp_determinations(assessment_id,outcome,rationale,is_current,is_committee_override,override_reason); audit history.

- **Disposition:** No confirmed defect found in the inspected scenario path. Execute the specified journey with isolated QA fixtures; verify persisted results after reload and role handoff.

- **Earlier DEF-E3-56:** Do not carry forward the old disabled-button result as a confirmed current dead end: the assessment workspace now has Committee → Assign (lines 504–523). Refer is enabled after assignment; Record determination status transition requires a finalized determination. Committee creation is a separate permission, not an entitlement of every supervisor.

## T05-04-C — READY_FOR_QA

- **Screen / clicks:** `/fpa/assessments/:id → Committee; /fpa/committee; individual → Determinations`. Committee → select committee → Assign; Current status → Refer to committee with rationale; committee member records vote/recusal; Determinations → Record determination with outcome and rationale, effective dates; authorized override requires documented reason.

- **Role / authority:** fit_and_proper.workflow_action; fit_and_proper_committee permissions + committee membership; fit_and_proper_determinations.approve; override_committee only for override.

- **Trace:** Workspace assignCommittee → fp_assessment_assign_committee; status → fp_assessment_set_status + fp_check_assessment_transition; votes → fp_committee_cast_vote; decision → fp_determination_record + fp_check_determination_finalize + coordination gate + audit.

- **Read back:** fp_assessments(status,committee_id); fp_committee_members(user_id,is_active,vote_weight); fp_committee_votes(assessment_id,member_id,vote,justification); fp_determinations(assessment_id,outcome,rationale,is_current,is_committee_override,override_reason); audit history.

- **Disposition:** No confirmed defect found in the inspected scenario path. Execute the specified journey with isolated QA fixtures; verify persisted results after reload and role handoff.

- **Earlier DEF-E3-56:** Do not carry forward the old disabled-button result as a confirmed current dead end: the assessment workspace now has Committee → Assign (lines 504–523). Refer is enabled after assignment; Record determination status transition requires a finalized determination. Committee creation is a separate permission, not an entitlement of every supervisor.

## T05-05-A — DEFECT

- **Screen / clicks:** `/fpa/individuals/:id → Conditions and Roles`. Add condition → description/category/due date/monitoring owner/evidence type; submit; attach/review evidence before Satisfy; on role set reassessment cycle; inspect person/entity next-due state.

- **Role / authority:** fit_and_proper_conditions.create/edit/approve; F&P edit for cycle.

- **Trace:** FpConditionsPanel → fp_condition_create/fp_condition_set_status; FpConditionEvidencePanel → evidence operations; role cycle → fp_role_set_reassessment_cycle. Server RPC checks current determination, due date, accepted evidence; direct-write escape remains D1.

- **Read back:** fp_conditions(determination_id,individual_id,status,due_date,monitoring_owner,evidence_type,satisfied_at); fp_condition_evidence; fp_condition_events; fp_individual_roles(next_reassessment_due,reassessment_cycle_months,is_current); entity_appointments(status,effective_to).

- **D8: HIGH — Appointment cessation does not synchronize canonical appointments.** `supabase/migrations/20260821124658_0f340f2d-1581-4797-a1ff-ddd595dde433.sql:142-195,238-282; src/pages/fpa/FpaIndividualProfile.tsx:419-432`. fp_role_create/ fp_role_end write only fp_individual_roles. Live triggers on this table contain only _fp_touch_updated_at: there is no canonical appointment synchronization trigger. Cessation clears next_reassessment_due and ends the F&P role, but entity_appointments stays current. Person 360 reads entity_appointments separately from F&P roles, exposing contradictory appointment status. **Smallest safe fix:** Use an explicit bridge from fp role to canonical appointment (do not match by display name). In the governed cessation operation lock the bridged appointment, validate entity/person scope, end-date it and update status in the same transaction, with provenance/audit. For appointment creation require the applicable approval flow before publishing canonical approval. Do not bulk backfill uncertain links.

## T05-05-B — DEFECT

- **Screen / clicks:** `/fpa/individuals/:id → Conditions and Roles`. Add condition → description/category/due date/monitoring owner/evidence type; submit; attach/review evidence before Satisfy; on role set reassessment cycle; inspect person/entity next-due state.

- **Role / authority:** fit_and_proper_conditions.create/edit/approve; F&P edit for cycle.

- **Trace:** FpConditionsPanel → fp_condition_create/fp_condition_set_status; FpConditionEvidencePanel → evidence operations; role cycle → fp_role_set_reassessment_cycle. Server RPC checks current determination, due date, accepted evidence; direct-write escape remains D1.

- **Read back:** fp_conditions(determination_id,individual_id,status,due_date,monitoring_owner,evidence_type,satisfied_at); fp_condition_evidence; fp_condition_events; fp_individual_roles(next_reassessment_due,reassessment_cycle_months,is_current); entity_appointments(status,effective_to).

- **D1: HIGH — F&P condition and assessment direct-write bypass.** `supabase/baseline/82_policies.sql:572,594; supabase/migrations/20260721134624_580a5cde-b8ea-400d-b7cc-c17fb4301b1d.sql:238`. Deployed authenticated grants still include INSERT/UPDATE/DELETE on fp_conditions and fp_assessments. The permissive condition ALL policy accepts generic fit_and_proper.edit/workflow_action, bypassing fp_condition_set_status approval permission and accepted-evidence check. fp_condition_lifecycle checks waiver/breach text, but does not check accepted evidence or approval permission. This contradicts fpGovernedOps.ts claim that canonical direct DML is revoked. Assessment UPDATE similarly bypasses the governed command audit. **Smallest safe fix:** Add a migration: REVOKE INSERT, UPDATE, DELETE ON public.fp_conditions, public.fp_assessments FROM authenticated; keep SELECT and explicitly grant EXECUTE only on governed operations. Review all callers before rollout; retain service_role grants. Test a generic editor attempting direct status=satisfied without accepted evidence; it must fail.

## T05-05-C — DEFECT

- **Screen / clicks:** `/fpa/individuals/:id → Conditions and Roles`. Add condition → description/category/due date/monitoring owner/evidence type; submit; attach/review evidence before Satisfy; on role set reassessment cycle; inspect person/entity next-due state.

- **Role / authority:** fit_and_proper_conditions.create/edit/approve; F&P edit for cycle.

- **Trace:** FpConditionsPanel → fp_condition_create/fp_condition_set_status; FpConditionEvidencePanel → evidence operations; role cycle → fp_role_set_reassessment_cycle. Server RPC checks current determination, due date, accepted evidence; direct-write escape remains D1.

- **Read back:** fp_conditions(determination_id,individual_id,status,due_date,monitoring_owner,evidence_type,satisfied_at); fp_condition_evidence; fp_condition_events; fp_individual_roles(next_reassessment_due,reassessment_cycle_months,is_current); entity_appointments(status,effective_to).

- **D8: HIGH — Appointment cessation does not synchronize canonical appointments.** `supabase/migrations/20260821124658_0f340f2d-1581-4797-a1ff-ddd595dde433.sql:142-195,238-282; src/pages/fpa/FpaIndividualProfile.tsx:419-432`. fp_role_create/ fp_role_end write only fp_individual_roles. Live triggers on this table contain only _fp_touch_updated_at: there is no canonical appointment synchronization trigger. Cessation clears next_reassessment_due and ends the F&P role, but entity_appointments stays current. Person 360 reads entity_appointments separately from F&P roles, exposing contradictory appointment status. **Smallest safe fix:** Use an explicit bridge from fp role to canonical appointment (do not match by display name). In the governed cessation operation lock the bridged appointment, validate entity/person scope, end-date it and update status in the same transaction, with provenance/audit. For appointment creation require the applicable approval flow before publishing canonical approval. Do not bulk backfill uncertain links.

## T05-06-A — DEFECT

- **Screen / clicks:** `/fpa/individuals/:id → Roles; /persons/:personPartyId; Entity 360 → Governance`. Add role/appointment; complete approval where applicable; Cease role with reason; reload canonical Person and Entity 360. Try cessation while linked assessment is open.

- **Role / authority:** F&P create/edit; canonical appointment read permission.

- **Trace:** fpRoleCreate/fpRoleEnd → fp_role_create/fp_role_end; duplicate current role and open-linked-assessment guards exist, but writes stop at fp_individual_roles. Canonical Entity/Person 360 reads entity_appointments independently.

- **Read back:** fp_individual_roles(is_current,effective_to,next_reassessment_due); fp_assessments(role_id,status); entity_appointments(fp_individual_id,person_party_id,entity_id,status,regulatory_approval_status,effective_to); fp_individual_party_links.

- **D8: HIGH — Appointment cessation does not synchronize canonical appointments.** `supabase/migrations/20260821124658_0f340f2d-1581-4797-a1ff-ddd595dde433.sql:142-195,238-282; src/pages/fpa/FpaIndividualProfile.tsx:419-432`. fp_role_create/ fp_role_end write only fp_individual_roles. Live triggers on this table contain only _fp_touch_updated_at: there is no canonical appointment synchronization trigger. Cessation clears next_reassessment_due and ends the F&P role, but entity_appointments stays current. Person 360 reads entity_appointments separately from F&P roles, exposing contradictory appointment status. **Smallest safe fix:** Use an explicit bridge from fp role to canonical appointment (do not match by display name). In the governed cessation operation lock the bridged appointment, validate entity/person scope, end-date it and update status in the same transaction, with provenance/audit. For appointment creation require the applicable approval flow before publishing canonical approval. Do not bulk backfill uncertain links.

## T05-06-B — DEFECT

- **Screen / clicks:** `/fpa/individuals/:id → Roles; /persons/:personPartyId; Entity 360 → Governance`. Add role/appointment; complete approval where applicable; Cease role with reason; reload canonical Person and Entity 360. Try cessation while linked assessment is open.

- **Role / authority:** F&P create/edit; canonical appointment read permission.

- **Trace:** fpRoleCreate/fpRoleEnd → fp_role_create/fp_role_end; duplicate current role and open-linked-assessment guards exist, but writes stop at fp_individual_roles. Canonical Entity/Person 360 reads entity_appointments independently.

- **Read back:** fp_individual_roles(is_current,effective_to,next_reassessment_due); fp_assessments(role_id,status); entity_appointments(fp_individual_id,person_party_id,entity_id,status,regulatory_approval_status,effective_to); fp_individual_party_links.

- **D8: HIGH — Appointment cessation does not synchronize canonical appointments.** `supabase/migrations/20260821124658_0f340f2d-1581-4797-a1ff-ddd595dde433.sql:142-195,238-282; src/pages/fpa/FpaIndividualProfile.tsx:419-432`. fp_role_create/ fp_role_end write only fp_individual_roles. Live triggers on this table contain only _fp_touch_updated_at: there is no canonical appointment synchronization trigger. Cessation clears next_reassessment_due and ends the F&P role, but entity_appointments stays current. Person 360 reads entity_appointments separately from F&P roles, exposing contradictory appointment status. **Smallest safe fix:** Use an explicit bridge from fp role to canonical appointment (do not match by display name). In the governed cessation operation lock the bridged appointment, validate entity/person scope, end-date it and update status in the same transaction, with provenance/audit. For appointment creation require the applicable approval flow before publishing canonical approval. Do not bulk backfill uncertain links.

## T05-06-C — DEFECT

- **Screen / clicks:** `/fpa/individuals/:id → Roles; /persons/:personPartyId; Entity 360 → Governance`. Add role/appointment; complete approval where applicable; Cease role with reason; reload canonical Person and Entity 360. Try cessation while linked assessment is open.

- **Role / authority:** F&P create/edit; canonical appointment read permission.

- **Trace:** fpRoleCreate/fpRoleEnd → fp_role_create/fp_role_end; duplicate current role and open-linked-assessment guards exist, but writes stop at fp_individual_roles. Canonical Entity/Person 360 reads entity_appointments independently.

- **Read back:** fp_individual_roles(is_current,effective_to,next_reassessment_due); fp_assessments(role_id,status); entity_appointments(fp_individual_id,person_party_id,entity_id,status,regulatory_approval_status,effective_to); fp_individual_party_links.

- **D8: HIGH — Appointment cessation does not synchronize canonical appointments.** `supabase/migrations/20260821124658_0f340f2d-1581-4797-a1ff-ddd595dde433.sql:142-195,238-282; src/pages/fpa/FpaIndividualProfile.tsx:419-432`. fp_role_create/ fp_role_end write only fp_individual_roles. Live triggers on this table contain only _fp_touch_updated_at: there is no canonical appointment synchronization trigger. Cessation clears next_reassessment_due and ends the F&P role, but entity_appointments stays current. Person 360 reads entity_appointments separately from F&P roles, exposing contradictory appointment status. **Smallest safe fix:** Use an explicit bridge from fp role to canonical appointment (do not match by display name). In the governed cessation operation lock the bridged appointment, validate entity/person scope, end-date it and update status in the same transaction, with provenance/audit. For appointment creation require the applicable approval flow before publishing canonical approval. Do not bulk backfill uncertain links.

## SUSPECT / limits (not counted as defects)

- Cross-entity scope on SECURITY DEFINER F&P commands deserves a dedicated audit: several inspected bodies enforce module permission without a visible subject-read predicate. No exploit was executed; do not infer universal cross-regulator writes from this observation.
- Entity360 section hooks request 200 rows at offset zero; larger-history completeness/pagination needs boundary QA.
- Earlier DEF-E3-49 messaging was reported fixed in the tracker; no new finding is raised from stale history. DEF-E4-27 was not independently reproduced.
- Passport identity uniqueness must include issuing jurisdiction; the confirmed defect is missing passport duplicate checking, not an assertion that all duplicate names are the same person.
- End-to-end real OTP delivery, clean-file scanning, notification delivery and production-provider screening need owner-approved QA inboxes/files and configured providers. These are execution prerequisites, not evidence that the implemented code is missing. No test is labelled BLOCKED merely because this review was read-only.

## Defects to fix (ordered by impact)

### D1 — HIGH — F&P condition and assessment direct-write bypass

- **Cases:** T05-03-B, T05-05-B
- **Location:** `supabase/baseline/82_policies.sql:572,594; supabase/migrations/20260721134624_580a5cde-b8ea-400d-b7cc-c17fb4301b1d.sql:238`
- **Root cause:** Deployed authenticated grants still include INSERT/UPDATE/DELETE on fp_conditions and fp_assessments. The permissive condition ALL policy accepts generic fit_and_proper.edit/workflow_action, bypassing fp_condition_set_status approval permission and accepted-evidence check. fp_condition_lifecycle checks waiver/breach text, but does not check accepted evidence or approval permission. This contradicts fpGovernedOps.ts claim that canonical direct DML is revoked. Assessment UPDATE similarly bypasses the governed command audit.
- **Proposed change (not applied):** Add a migration: REVOKE INSERT, UPDATE, DELETE ON public.fp_conditions, public.fp_assessments FROM authenticated; keep SELECT and explicitly grant EXECUTE only on governed operations. Review all callers before rollout; retain service_role grants. Test a generic editor attempting direct status=satisfied without accepted evidence; it must fail.

### D2 — HIGH — Registration read access uses legacy role names, not regulator/module scope

- **Cases:** T03-01-B
- **Location:** `supabase/baseline/82_policies.sql:955; src/pages/admin/RegistrationReviewDetail.tsx:119`
- **Root cause:** The deployed registrations SELECT policy grants every analyst, supervisor and licensing_officer every registration, without a regulator or entity predicate. Staff detail selects the complete row. This is a confirmed server read boundary gap for the wrong-regulator actor explicitly requested in T03-01-B; no mutation exploit is claimed.
- **Proposed change (not applied):** Replace the legacy staff SELECT policy with has_permission(auth.uid(),'registration_management','view') AND a governed sector/regulator coverage predicate (join registrations.sector_id to sectors.regulator_id and the caller's regulator assignment); retain own-user SELECT and explicit super-admin exception. Do not equate any legacy analyst role with registration access.

### D3 — HIGH — Structural apply ignores operation and silently drops profile targets

- **Cases:** T03-03-A, T03-03-B, T03-03-C, T03-05-A, T03-05-B, T03-05-C
- **Location:** `supabase/migrations/20260830112757_73602378-3c1c-4278-9dc9-318880ab67af.sql:319-399`
- **Root cause:** The deployed entity_change_set_transition apply loop branches only on target_table, never operation or target_record_id. Ownership/relationship/appointment items always INSERT. UPDATE/REMOVE cannot supersede/end the original. Other targets fall through without an error, yet the change set becomes APPLIED and structure_version increments. Thus profile changes can be reported applied with zero canonical writes.
- **Proposed change (not applied):** Before any apply, validate every target/operation and reject unsupported items. For ownership UPDATE: lock the target by id AND owned_entity_id=v_cs.entity_id, close/supersede its current version and insert the replacement atomically. For REMOVE: end-date/supersede only the scoped target. Implement explicit governed profile/address targets; otherwise RAISE EXCEPTION, never mark APPLIED. Validate all items before applying any.

### D4 — HIGH — No ownership/UBO or structural change authoring journey

- **Cases:** T03-03-A, T03-05-A, T03-05-C
- **Location:** `src/pages/entities/EntityStructureHub.tsx:86-99,219-251; src/hooks/useWaveB.ts:410-419; src/components/entity-detail/Entity360SectionView.tsx:50-52`
- **Root cause:** The ownership tab is a read table/tree. The change-set hook exposes transition only; entity_change_set_create has no frontend caller (only generated Supabase types). Entity360 section actions expose identity register/verify, not ownership add/edit/remove. There is no browser handler collecting an owner, direct/indirect interest, control or UBO proposal.
- **Proposed change (not applied):** Add a guarded ownership proposal dialog to the ownership section with owner-party selector, direct/indirect, economic/voting/beneficial percentages, controller/UBO flags, dates and evidence. Call entity_change_set_create with scoped target/operation/id; submit through entity_change_set_transition. Expose edit/remove for existing rows only after D3 is fixed. Keep server 0..100 checks; do not write ownership_interests directly.

### D7 — HIGH — Profile initiation loses appointment/entity linkage

- **Cases:** T05-01-A, T05-01-C
- **Location:** `src/pages/fpa/FpaIndividualProfile.tsx:838-842; src/pages/fpa/FpaInitiation.tsx:337-344; src/lib/fpGovernedOps.ts:29-47`
- **Root cause:** The individual profile startAssessment calls fpAssessmentInitiate with individualId and assessmentType only. The server persists optional role_id/licensee_id as NULL. The initiation screen also sets both NULL for a person with multiple current roles rather than requiring an appointment selection. An existing appointment therefore does not reliably link to its assessment.
- **Proposed change (not applied):** Require explicit appointment selection for appointment-based assessments. Fetch selected role, verify role.individual_id matches subject and role entity matches selected entity on the server, then pass/persist roleId and licenseeId. Preserve genuinely person-only assessment types explicitly; do not infer an arbitrary latest role. Application linkage must use the governed post-licensing linkage path, not a guessed application id.

### D8 — HIGH — Appointment cessation does not synchronize canonical appointments

- **Cases:** T05-05-A, T05-05-C, T05-06-A, T05-06-B, T05-06-C
- **Location:** `supabase/migrations/20260821124658_0f340f2d-1581-4797-a1ff-ddd595dde433.sql:142-195,238-282; src/pages/fpa/FpaIndividualProfile.tsx:419-432`
- **Root cause:** fp_role_create/ fp_role_end write only fp_individual_roles. Live triggers on this table contain only _fp_touch_updated_at: there is no canonical appointment synchronization trigger. Cessation clears next_reassessment_due and ends the F&P role, but entity_appointments stays current. Person 360 reads entity_appointments separately from F&P roles, exposing contradictory appointment status.
- **Proposed change (not applied):** Use an explicit bridge from fp role to canonical appointment (do not match by display name). In the governed cessation operation lock the bridged appointment, validate entity/person scope, end-date it and update status in the same transaction, with provenance/audit. For appointment creation require the applicable approval flow before publishing canonical approval. Do not bulk backfill uncertain links.

### D5 — MEDIUM — Existing entity address matching is absent

- **Cases:** T03-02-A, T03-02-B, T03-02-C
- **Location:** `src/pages/registration/EntityIdentification.tsx:80; supabase/baseline/40_functions.sql (entity_resolve_identity); deployed function in /tmp/cert/readmodels.sql:493-614`
- **Root cause:** Identification accepts legal name and typed identifier, while entity_resolve_identity uses identifier, licence number and name-only candidate scores. It has no address input comparison or address candidate signal. The specified name/identifier/address matching journey is incomplete, even though identifier reuse exists.
- **Proposed change (not applied):** Add an address search input/payload and normalized address candidate signals in entity_resolve_identity. Address must be a review signal, not sole deterministic identity. Persist the signal in entity_match_candidates.signals and keep ambiguous results in resolution review.

### D6 — MEDIUM — Passport-only duplicate person creation is not checked

- **Cases:** T03-04-A, T03-04-B, T03-04-C
- **Location:** `supabase/migrations/20260821124658_0f340f2d-1581-4797-a1ff-ddd595dde433.sql:5-55`
- **Root cause:** fp_individual_create checks duplicates only by exact national_id or email, then stores passport_number independently. Two differently named/email passport-only submissions with the same passport pass this explicit duplicate check. Typed person identity is not consistently reused. No claim is made that every identity subtype is broken.
- **Proposed change (not applied):** Normalize identifier values by type and issuing jurisdiction; include passport in the governed duplicate lookup and unique identity constraint where the domain permits uniqueness. Return a candidate/reuse response rather than creating a second subject. Preserve distinct jurisdictions and ambiguous matches.

## Counts

- Open IDs: 28
- READY_FOR_QA: 6
- DEFECT: 22
- BLOCKED: 0
- Unique confirmed defects: 8
