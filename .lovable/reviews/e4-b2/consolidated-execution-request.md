# Consolidated execution request v3 - 2 Dec 2026 06:40 UTC

Nothing here is applied or deployed. S1 is applied (`s1/s1-results.md`). Statements and undo: `sql/v2/`. Function changes: `proposed/` (full file + diff against the live function). Review documents with complete statement, undo, dependencies, impact and tests: `review/`.

| Item | Defect | Exact change | Undo | Depends on | State |
|---|---|---|---|---|---|
| S2 Role authority, strict scope | DEF-E4-01/02/12 | `sql/v2/s2-role-authority.sql` | yes | S1 | Ready - `review/S2-review.md` (with impact assessment) |
| S3 Account creation | DEF-E4-01 | `proposed/create-web-user.diff` | redeploy current | S2 | Ready with S2 |
| S4 Reset / status / edit / delete | DEF-E4-02 | `proposed/toggle-user-status.diff`, `manage-web-user.diff` | redeploy current | S2 | Ready with S2 |
| S5 Portal defaults closed | DEF-E4-09 | `sql/v2/s5-seed-portal-defaults-revoke.sql` | yes | none | Ready - `review/S5-review.md` |
| S6 Portal access requests | DEF-E4-06 | `sql/v2/s6-entity-access-request-authority.sql` | yes | none | Ready - `review/S6-review.md` |
| S7 Scoped account visibility | DEF-E4-03 | `sql/v2/s7-profiles-read-for-user-admins.sql` | yes | S2 | Ready - `review/S7-review.md` |
| S9 Correspondence source access + recipient binding | DEF-E3-84 | `proposed/send-correspondence.diff` | redeploy current | none | Ready (S9a + S9b in one diff) |
| S10 Internal overdue notices in-app only | DEF-E4-04 | `sql/v2/s10-overdue-in-app-only.sql` (one settings row) | yes | none | Ready |
| S11 Receipt issue authority | DEF-E4-07 | `sql/v2/s11-receipt-issue.sql` | yes | none | Ready |
| S12 Sign-up cannot create staff or institution profiles | DEF-E4-11 Critical | `sql/v2/s12-signup-trigger.sql` + `proposed/create-web-user.diff`, `approve-pre-licensee.diff` (functions first) | yes | functions deployed first | Ready - highest priority |
| S13 Primary User assignment scope | (S1 review) | `sql/v2/s13-assign-primary-user-scope.sql` | yes | S2 | Ready |
| S14 QA-origin notices only to QA identities in-app | DEF-E4-13 | `proposed/dispatch-notification-event.diff` | redeploy current | none | Ready |
| S15 Security Events readable with "view security" | DEF-E4-16 | `sql/v2/s15-security-events-read.sql` | yes | none | Ready |
| S8 Forgot-password email | DEF-E4-05 | none | - | - | No change; case verified to the refusal boundary only |
| Profile edits not in the activity log | DEF-E4-15 | not written | - | - | Design needed (database trigger) |

Suggested order: S12 (functions, then statement) -> S2 + S3 + S4 -> S13 -> S5 -> S6 -> S11 -> S9 -> S10 -> S14 -> S15 -> regulators assigned by a Super Administrator -> S7.

None of the proposed function files has been compiled or deployed; each is the live file plus the marked block. Rolled-back database tests listed in the review documents run only after approval.

## S12 - sign-up (DEF-E4-11, Critical)
Read-only facts, 2 Dec 2026: public sign-up is ON and new accounts are confirmed automatically. The sign-up routine copies `role` and `user_type` from the caller's sign-up details, so a direct sign-up request can produce a profile marked as staff (for example admin + employee). `is_internal_staff` and the live `manage-web-user` function trust that profile field. Not exercised - a test would create a privileged account.

Every account-creating path was read:

| Path | Who can call | How role / type is set | Effect of S12 |
|---|---|---|---|
| Public sign-up (browser, direct request) | anyone | caller's details | forced to applicant or pre-licence registrant; account type ignored |
| `register-pre-licensee` | public, captcha + code checks | fixed pre-licence role | unchanged |
| `create-web-user` | holder of create accounts | server decides, then profile updated with service rights | marked server-provisioned; unchanged result |
| `approve-pre-licensee` | approving officer | fixed Primary User, profile updated afterwards | marked server-provisioned; unchanged result |
| `bootstrap-break-glass-admin` | project secret, fixed address | writes the profile itself | unchanged |
| `cert-v2-user-fixtures` | certification guard (off) | writes the profile itself | unchanged |
| Bootstrap Super Administrator address rule | sign-up with the configured address | settings value | unchanged (not widened) |

The marker is the server-only application metadata of the account, which a public sign-up cannot set. Supplied regulator, institution and status are never read by the sign-up routine; they are protected on the profile by S1.

Tests after approval (rolled back or on disposable synthetic sign-ups that are removed): sign-up with role admin + employee -> applicant profile, no staff level; sign-up with Primary User role -> applicant; ordinary sign-up -> applicant; pre-licence registration -> registrant row; employee creation and Primary User provisioning through their screens -> same profile as today.

## S13 - Primary User assignment
`assign_primary_user` accepts any built-in administrator for any institution and any target account. Added: institution must be inside the caller's regulators (strict, Super Administrator excepted); the target may not be a staff account, an account of another institution, or a holder of a staff or protected role.

## S14 - DEF-E4-13
Cause: the approved E2 rule withholds only external email for QA-origin events; in-app notices go to every resolved recipient, including genuine administrators. Change: for QA-origin events an in-app notice is delivered only to recipients recorded as QA identities; other recipients get a "withheld" log row. Genuine events are untouched.

## S9b - recipient binding
Recipient must be the record's applicant or owner, an active member of its institution, or a participant of one of its threads; a typed address must equal such a person's address. A Super Administrator may send elsewhere with a written reason, which is audited.

## S11 - receipts
Issue allowed for: the payer of that payment (the application journey issues the receipt right after settlement), finance staff with edit authority, Super Administrator. A holder of view access only can still read an issued receipt but can no longer create one.

## Screen permission corrections
The seven label-only buttons (access-request review x2, decision x2, receipt issue, two portal request actions) get real hiding in the same release as S6 and S11, then three-way verification. Not started: the server rules they must mirror are not applied yet.
