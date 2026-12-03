# EV-E4-32 - Security closure round, 3 Dec 2026 13:20-14:00 UTC

Owner approval: plan card 13:18 UTC with ten conditions. Scan basis: deep scan completed 12:07 UTC (13 Critical code, 1 Critical database, 61 + 38 warnings). Digest: `scan-2026-12-03-1207.json`.

## Database changes applied (exact text in drizzle/migrations)
| No. | Item | Self-test inside the change (rolled back) |
|---|---|---|
| 0066 | DEF-E4-61 provider "verified" marker server-only (trigger on integration_connections) | Super Administrator update refused; other settings still editable; signed-in insert with marker refused; trusted backend allowed |
| 0067 | Classification impact routine: fixed look-ups, no built commands; caller check unchanged | no EXECUTE/format left; licensee count equals direct count; unknown type unsupported |
| 0068 | DEF-E4-62 duplicate decisions: triage authority + all-regulators cover of both complaints; direct writes removed | no caller, QA applicant, view-only account (if any) refused; Super Administrator allowed; unknown pair refused; three routines refuse; record unchanged; no write rule or privilege left |
| 0069 | DS-2 stage 4: central request gate (`pgrst.db_pre_request`), storage rule, live-update table rules | for a Super Administrator and an ordinary account: off = pass; on = data and routine calls refused; status and sign-out calls pass; passed check opens only that session; other session refused; revoked and expired refused; signed-out and trusted backend pass; check left on for nobody |
| 0070 | DEF-E4-64 sweep: 38 internal routines closed to signed-in sessions | dependency guard (no caller-rights routine, rule, default or view uses them); read-back: no client role can run, trusted backend can |

Rollback rule for all five: enforcement is never removed; a faulty statement is corrected by a new change. Emergency only for 0069: `ALTER ROLE authenticator RESET pgrst.db_pre_request; NOTIFY pgrst, 'reload config';` (equivalent to today while no account has the check on).

## Code changes deployed
- `_shared/secondFactorGate.ts` in front of 86 backend functions (all except the two code functions); refuses a user session unless the database answers "passed"; forged tokens 401; check unavailable 503.
- `AuthContext`: asks the server first; a pending session gets the code step without reading the profile, profile loads after the check.
- DEF-E4-65 `send-notification`: "dispatch" and "process_queue" server-only (no screen or function used them).
- DEF-E4-63 manual chapters moved out of the app into the `user-manual` function; staff-only chapters returned only when the database confirms staff.
- DEF-E4-66 formula-safe text in eight spreadsheet exports (`csvSafe.ts`).
- Lint: four new findings in the event dispatcher removed. Permission register: `complaint_management.create` dispositioned (unused by screens since DEF-E4-57).

## Live checks run (signed-out / forged caller only)
- Gate marker header `x-second-factor-gate: on` present on a live data request; role setting read back; 0 accounts with the check on.
- Signed-out: `second_factor_satisfied`, `decide_duplicate_pair` -> 401; provider marker update -> no row changed; `send-notification` dispatch/process_queue -> 401; forged user token on three functions -> 401; public registry still 200.

## Not proven (needs a signed-in QA session)
Every positive path and every signed-in refusal: second sign-in code step end to end with the check on for one QA account, storage and live-update refusal for a pending session, duplicate decision by a triage officer in and out of scope, settings editor saving a connection, manual page for staff and for an institution user, exports opened in a spreadsheet.

## Routine sweep status
1,740 owner-rights routines callable by signed-in sessions; 455 carry no recognised caller check; 132 of those write. 38 closed (0070). 15 are called by screens and 79 are supervisory/returns/conduct/SLA routines whose check may sit in a helper not recognised by the catalogue query: listed in `routine-sweep-candidates.json`, review outstanding (package v12 group R). 323 read-only routines without a recognised check: review outstanding.

## Observation
DEF-E4-67 (Low): manual screenshots of staff screens are public static files under /user-manual/screenshots (synthetic data only).

## Deep scan result of 2026-12-03 14:11 UTC (run against commit 9352d1871 — before the 0066–0070 commit 951e7664d)

- Scan status: **incomplete**; 14 Critical + 70 Warning code findings stored; database scan 0 Critical / 38 Warning / 29 info; dependency and connector scans clear.
- All 14 Critical entries carry earlier dates (09:03–12:07 UTC) — they were carried over, not re-evaluated against today's fixes. None is new.
- Mapping of the 14 to fixes already in the code (all remain **Fixed — Verification Pending**; none marked fixed in the scanner):
  - second sign-in check skipped (5 entries) → DS-2 stage 4, migration 0069 + shared function gate
  - arbitrary email sending (4 entries) → DS-1 / DEF-E4-65 (caller-controlled recipient and wording stripped for signed-in callers; confirmed present in `dispatch-notification-event`)
  - invited account claimed by email → N1 / DEF-E4-49, migration 0065
  - file extraction trusts stored path → DS-5 (object now opened with caller's own storage rights; confirmed present in `document-extract`)
  - screening provider marked verified → DEF-E4-61, migration 0066
  - complaint duplicate marking → DEF-E4-62, migration 0068
  - staff-only guidance readable → DEF-E4-63
- 10 new Warning entries this run:
  1. FPA monitoring / initiation log / upcoming-cycles exports accept formulas (3) → **fixed this turn** (DEF-E4-66 extended): 10 further export writers now use `csvSafeText`; guard test in `src/test/csvSafe.test.ts` fails if any future export skips it.
  2. Legal referral can be inserted already "completed" without an opinion — `application_legal_referrals` insert rule. Open, database change, needs approval.
  3. `create-web-user`: create permission can grant a supervisor role. Open, needs approval.
  4. `run-scheduled-reports`: report-run access can run another user's saved report. Open.
  5. `evaluate-complaint-triage`: triage outside the caller's regulator scope. Open (belongs to all-regulators item E, held).
  6. `dispatch-notification-event`: a signed-in caller can trigger an event for a record that is not theirs. Open.
  7. `test-smtp-email`: test send accepts any recipient (2 entries). Open; no test email sent.
- A fresh deep scan against the current commit is still required before any Critical is treated as cleared.
