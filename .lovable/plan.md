# Actionable final-approval prerequisite details

## What was confirmed (read-only, this session)

- The panel on the application page shows one line per prerequisite and, for forms, only a count ("1 of 1 required form(s) not yet submitted"). That sentence is composed in the browser from two numbers; the server sends no form names or reasons.
- The server check behind final approval decides the forms prerequisite only from each requirement's status. It never looks at the answers.
- Mandatory fields are checked only in the browser while the applicant fills the form. No server routine evaluates them today, so there is no server source for "missing fields" yet.
- Form definitions live in the pinned form version (stored layout, with a per-field table for most versions). 214 of 245 versions have per-field rows; the rest rely on the stored layout only.
- Existing evidence, APP-2026-002022 (the application currently open): one required form, "Credit Union Pre-License Application FormM". The requirement is Pending and not linked to any response, yet a submitted response on the same pinned version with 82 answers exists. The true cause is incorrect requirement-to-response linkage, not an unsubmitted form. Today's message misreports it.
- Across all applications: 7 requirements Submitted and linked, 4 Pending and unlinked.
- Applicants have no access to the staff prerequisite check; there is no applicant-safe equivalent.

## What will be built

### 1. Server diagnosis per required form (read-only)

A new read-only server routine returns, for every requirement bound to an application:

- form name, pinned version, required or optional, requirement status
- matching response and its status (none, draft, submitted), and when it was submitted
- one diagnosis:

```text
CLEAR                     submitted and linked
NOT_STARTED               no response exists
DRAFT_INCOMPLETE          draft saved, mandatory items missing
DRAFT_NOT_SUBMITTED       draft complete, not submitted
SUBMITTED_NOT_LINKED      submitted response exists, requirement not linked
VERSION_MISMATCH          submitted on a different version than the pinned one
CONFIGURATION_MISSING     no requirements bound, or form/version/fields not available
WAIVED                    waived by the regulator
```

- for drafts (and as a note on submitted forms): missing mandatory items grouped by section, each with section name, field label, and whether it is a field or a document upload
- a plain blocking reason sentence, written once on the server and used on every screen

Field evaluation follows the same rules the form itself applies: display-only items ignored, hidden sections and hidden fields skipped, mandatory status adjusted by the form's own show/hide/require/unrequire conditions. Anything the server cannot evaluate with certainty (repeatable sections, table columns, a version without usable field definitions) is reported as "not evaluated at field level" and is never listed as missing.

### 2. Prerequisite check carries the details

The forms prerequisite in the existing final-approval check gains a `requirements` list from routine 1. Pass/fail logic, counts and all other prerequisites stay exactly as they are; the check stays read-only. A submitted form with unanswered mandatory items is shown as a note only and does not change the approval decision.

### 3. Applicant-safe view

A second routine returns only the forms-and-documents details, for the application's owner or an authorised submitter. It exposes no fit-and-proper, coordination or internal decision information.

### 4. Panel redesign (regulator screen)

- Cleared prerequisites: one compact row each, green tick for Clear, neutral for Not applicable.
- Failed prerequisites: an expandable row showing the server's blocking reason. Forms expand further to each form: name, status badge, diagnosis, missing items by section, and a link.
- The four situations are visually distinct: incomplete, not submitted, missing configuration, linkage problem.
- Links: "Open form" jumps to that form (and section) in the application's submitted-forms view; configuration problems link to form administration only for users allowed to manage forms.
- The count sentence composed in the browser is removed; the panel shows server text only. A failed read still shows "could not be checked", never "clear".
- The final-approval refusal message reuses the same server reasons.

### 5. Applicant screen

The application page and the forms page show the same form list with the same wording. The link opens the affected form and section, and appears only while the application is editable for the applicant; otherwise the item is shown without a link.

## Verification

- Read back the new routine for APP-2026-002022 and confirm it reports "Submitted response not linked to requirement" with the form name, and that the approval decision is unchanged. No record is modified; the prepared repair for that application stays unapplied.
- Read back the other 10 existing requirements and confirm each diagnosis matches its stored state.
- Database self-test inside a rolled-back transaction for each diagnosis, including a draft with a missing mandatory field, a missing document and a conditionally hidden field.
- Parity test: the same sample forms and answers run through the form's browser rules and the server routine must list the same missing items.
- Signed-out and wrong-user calls refused; applicant view returns nothing internal.
- Unit tests for the panel labels; full test suite, build and typecheck.
- Screen check in the running app needs a QA staff session and a QA applicant session; without them it is reported as not verified.

## Technical details

- One migration:
  - `application_form_requirement_details(_application_id uuid) returns jsonb` — STABLE, owner rights, execute revoked from PUBLIC/anon/authenticated. Reads `application_form_requirements`, `form_responses`, `form_templates`, `form_versions.schema_snapshot` (sections → rows → fields), falling back to `form_fields`.
  - `application_licensing_readiness` replaced with the same body plus `requirements` on the `forms_documents` gate.
  - `application_requirements_status_view(_application_id uuid)` — caller must be the applicant or pass `can_submit_application`; granted to authenticated.
  - Rollback: restore the previous `application_licensing_readiness` body and drop the two new routines; no data to revert.
- Frontend: `src/lib/licensingReadiness.ts` (types, diagnosis labels, remove client-built count sentence), `LicensingReadinessPanel.tsx` (Collapsible rows), a shared `FormRequirementList` used by `ApplicationDetail.tsx`, `ApplicationForms.tsx` and `PostLicenseApplicationForms.tsx`; section anchors on the form views.
- Tests: extend `src/test/licensingReadiness.test.ts`; add the parity fixture test.
- `src/lib/AGENTS.md`: record that form diagnosis and missing-field lists come only from the server routine.
- AML/CFT freeze, bulk intake, maker-checker rules and existing records are untouched.

## Optional ideas

- Make final approval refuse a submitted form that has unanswered mandatory items (changes the gate; separate approval).
- Expandable server detail for fees, fit-and-proper and coordination beyond the reasons already returned.
