# Applicant own-application correspondence access — 2026-12-16

## Approved rule

Owner selected **Yes, own applications only**: an applicant who is not yet licensed can see and reply to entity-facing threads linked to an application they filed, with no other institution correspondence.

## Cause

`correspondence_thread_visible` and `corr_threads_read` recognised only staff, institution membership and thread creators. `correspondence_work_queue` and `correspondence_thread_feed` also returned an empty result immediately when the caller had no licensed-institution profile. The pre-licence applicant therefore received an empty My Correspondence list even when an application thread could otherwise belong to them.

## Applied change

Migration: `drizzle/migrations/0119_applicant_own_application_correspondence.sql`.

Exact applied source: `.lovable/reviews/correspondence/applicant-own-application-correspondence.sql` (byte-for-byte comparison passed).

- Own-application access requires `source_type = 'application'`, a real `source_id`, and `applications.applicant_id = auth.uid()` / the supplied user ID.
- A typed `source_reference` is not an access link.
- External access requires `is_entity_facing = true`; staff-only notes remain filtered by existing message policies.
- Unlicensed pre-licence applicants do not inherit the institution/creator fallback.
- Existing staff, licensed-institution and creator access for other external users is retained.
- Work queue, secondary feed, thread detail, messages, attachments and the existing `post_correspondence_message` command all converge on `correspondence_thread_visible`.
- `corr_threads_read` is explicitly `TO authenticated`; the migration tool rejected the first PUBLIC-policy attempt before running any SQL. The corrected migration then applied successfully.

Unapplied emergency rollback: `.lovable/reviews/correspondence/applicant-own-application-correspondence-rollback.sql`.

## Existing thread COR-2026-000019

Read-only records confirm that it has `source_id = NULL`, only typed `source_reference = APP-2026-002049`, institution **Apex Commercial Bank**, and only one internal staff note. The named applicant owns APP-2026-002049 (`source_id` would need to be `b5ba7112-dfb3-4b71-9e8f-21c336dbdec9`) and is a pre-licence applicant. No correctly linked threads existed for this applicant when checked. The existing business record was not altered and remains hidden.

For a real journey, staff should open APP-2026-002049 → **Communications** → **Case communications** → **New thread**, then send a normal non-internal message. That workflow supplies the real application ID automatically.

## Verification

- `bunx vitest run src/test/applicantCorrespondenceAccess.test.ts src/test/p12CorrespondenceConvergence.test.ts src/test/correspondenceDrafts.test.ts src/test/correspondenceRefresh.test.ts src/test/preLicenseeRoutes.test.ts --maxWorkers=2`: **5 files, 49 tests passed**.
- Live read-only schema inspection confirmed the installed functions, feed volatility and authenticated-only `corr_threads_read` policy.
- `/tmp/browser/applicant-correspondence/check.py`: real applicant screens with all remote responses mocked and no real account or writes. Passed list → open → reply through `post_correspondence_message` as non-internal portal input; a separate forbidden response produced no messages or reply control. Screenshots reviewed.
- Platform build entries after the migration and test changes: **build OK**.

Not certified: a live signed-in positive journey, because this applicant has no correctly linked entity-facing thread and no business record was created or edited for testing. No real emails, notifications, scheduler actions or publishing were triggered.
