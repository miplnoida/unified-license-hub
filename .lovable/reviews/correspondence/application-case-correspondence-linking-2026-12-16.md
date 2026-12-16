# Application correspondence linking — 2026-12-16

## Rule audited

A typed application number must resolve to the real accessible application, and its correspondence must inherit that application's institution. A typed reference or separate institution selection must not create a misleading thread. Existing records remain unchanged.

## Places checked

- **Correspondence → Work Queue → Capture correspondence:** was reference-only and allowed a different institution. Fixed in `IntakeForm.tsx`: exact case-insensitive application-number lookup, accessible-record requirement, canonical application ID/number, locked institution display, invalid/error refusal.
- **Application Detail → Communications → Case communications → New thread:** supplied `app.licensee_id`, but applications store `entity_id`. Fixed in `ApplicationDetail.tsx`; the same `IntakeForm` now resolves the case ID and locks the institution on this path too.
- **Complaint and conduct case communication panels:** read in `ComplaintDetail.tsx`, `InvestigationDetail.tsx` and `CaseThreadsPanel.tsx`. They pass existing case UUIDs, not typed application numbers; no application-reference defect found and no change made.
- **`useCreateCorrespondenceThread`:** the only creation caller is `IntakeForm`; transport is unchanged and the corrected values are sent.
- **`useLinkThreadCase` / manual relinking:** no screen caller exists. The server command now replaces the reference and institution from the linked application on future relinks.
- **Send Correspondence dialog and `send-correspondence` function:** require a real source UUID and derive the institution from that source record. They do not accept a typed application reference or create correspondence threads; no change needed.
- **Notification/background dispatch:** reads existing threads for notification routing and does not create or relink application correspondence; no change needed.
- **Database entry points:** the 18-argument `create_correspondence_thread` and `correspondence_thread_link_case` now enforce the same binding server-side. The remaining 11-argument creation overload has no source case/reference parameters and cannot create an application-linked thread. Anonymous execution remains disabled.

## Database change

Applied migration: `drizzle/migrations/0120_application_case_correspondence_linking.sql`.

The applied SQL is byte-identical to `application-case-correspondence-linking.sql`. Read-only inspection confirmed both live functions contain the application-institution binding and unknown-application refusal. Existing grants were preserved.

Unapplied rollback: `application-case-correspondence-linking-rollback.sql`, containing the exact pre-change function definitions.

## Verification

- 11 tests passed across `correspondenceApplicationLink.test.tsx`, `applicantCorrespondenceAccess.test.ts`, `correspondenceRefresh.test.ts` and `correspondenceDrafts.test.ts`.
- Build status: OK; `git diff --check` passed.
- Chromium rendered-form check with mocked backend responses passed:
  1. A previously selected wrong institution was replaced by Rodney Bay Community Credit Union Ltd after entering `app-2026-002049`.
  2. Capture sent `application-1`, canonical `APP-2026-002049` and `entity-1`.
  3. `APP-2026-999999` displayed the invalid-reference message and did not invoke creation.
- Screenshots: `application-case-correspondence-resolved.png` and `application-case-correspondence-invalid.png`.
- No real thread was created during verification, no email was sent and no existing business record was changed. COR-2026-000019 remains exactly reference-only and linked to its original institution.

## Still pending

A live signed-in staff-to-applicant positive journey has not been performed. It can now be checked through the normal browser workflow by creating a new, correctly linked, non-internal thread; no old thread was rewritten to manufacture that journey.
