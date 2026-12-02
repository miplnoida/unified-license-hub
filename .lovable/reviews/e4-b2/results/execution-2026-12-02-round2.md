# Execution record - 2 Dec 2026, 11:29-12:00 UTC (containment, S16 completion tests, DEF-E4-24, DEF-E3-46b)

Nothing in this record was applied to the database. Every database test ran as one statement that ends in a
deliberate failure, so all temporary changes were undone. Post-checks (read-only) after the runs: the five
routine fingerprints are the live ones, 0 S16 helper routines, 0 test complaints, 0 test links/memberships,
2 Super Administrators (unchanged), QA officer regulator still empty, officer role permissions unchanged,
pending Primary User change request still "Submitted", 0 roles hold "Assign Primary User".
Only existing synthetic QA accounts were used as test identities. No genuine account, no email, no publication.

## 1. Primary User containment - PREPARED, TESTED, NOT APPLIED
Files: `sql/v7/s16-containment-primary-user-replacement.sql` / `.rollback.sql`; test `tests/s16-containment.sql`
(full text) and `tests/s16-containment-run.sql` (the compact form actually run: it builds the same three routine
bodies from the live text; fingerprints replace=6b265830..., decide=efce14d1... equal those of the file; the
assign fingerprint is masked by the tool and is confirmed by construction, expected 7cecefae...).

Change (three routines, no data, no new table, no switch):
- shared routine `entity_primary_user_replace_internal`: refuses when the institution already has a different
  Primary User, before any record is changed (`PRIMARY_USER_REPLACEMENT_SUSPENDED_PENDING_S16`, state PU516);
- `assign_primary_user`: returns that refusal as its normal answer (`S16_NOT_READY`, 409);
- `entity_access_request_decide`: refuses approval of a "Primary User change" when the institution has a
  different Primary User - this also covers an incoming person who has no account yet, a path the shared
  routine alone would not have stopped (approval would have ended as "approved, account to be created").

| Check | Result |
|---|---|
| C1 officer without the permission | FORBIDDEN |
| C2 first-time assignment, institution has no Primary User | OK - 1 link, 1 membership, 1 audit row |
| C3 officer with permission replaces the Primary User | S16_NOT_READY |
| C4 same user again / C5 officer assigns self / C6 staff as target | ALREADY_PRIMARY / CONFLICT_OF_INTEREST / TARGET_NOT_ELIGIBLE (controls unchanged) |
| C7 backend calls the shared routine directly | refused (suspended) |
| C8 reviewer tries to decide | refused (maker-checker, unchanged) |
| C9 separate approver approves a Primary User change | refused (suspended); request stays UNDER_REVIEW |
| C10 same, incoming person has no account | refused (suspended); request stays UNDER_REVIEW |
| C11 Super Administrator, direct replacement | S16_NOT_READY |
| C12 Super Administrator approves the request | refused (suspended); request stays UNDER_REVIEW |
| Side effects after C3-C12 | none: links, memberships, revocations, audit rows, both accounts identical; 0 events on the blocked requests |
| C13 unrelated request (add user) approved | APPROVED, filing membership created |
| C14 Primary User change rejected | REJECTED (rejection stays possible) |
| Rollback inside the same cancelled statement | replace and decide fingerprints equal live (980bbbd1..., 5fc67a42...); assign masked by the tool; shared routine still not callable by signed-in users |

Not covered by this containment (recorded as DEF-E4-26, owner decision): `create-web-user` with account type
"primary" adds a Primary link and membership for a new account; in the section read no check for an existing
Primary User was seen. It does not end anyone's access, so it does not create the ended-link exposure; not tested.

## 2. S16 - behaviour tests COMPLETE, NOT APPLIED
Runs: `tests/s16-matrix-run.sql` (11:36 UTC, 26 routines + 8 rules + certificate rule, 9 institution-user states,
officer unscoped, officer scoped, Super Administrator) and `tests/s16-run4-and-def-e4-24.sql` (11:46 UTC).
Both report `mismatch=[]`: every routine and rule built from the live text equals the proposal file byte for
byte, which also proves the rollback file equals what is live today.
The Super Administrator and officer identities are synthetic (QA approver made Super Administrator, QA officer
given the institution's regulator, both only inside the cancelled statement). The earlier harness used a
genuine Super Administrator id for a read-only evaluation; that was removed.

Routines (26 of 26 measured; two of them in the earlier third run):

| State | Before (live) | After S16 |
|---|---|---|
| link active | licence read, return rows, return filing, external read, entity list, primary test, prudential action user, review of a return, staff-with-link reads (fit and proper, prudential, visible entities) | unchanged |
| link ended | return filing, prudential action user, review of a return, staff-with-link reads | no access |
| link expired (still flagged active) | return filing, entity list, primary test, prudential action user, review of a return, staff-with-link reads | no access |
| link future-dated | same as active | no access |
| membership current | filing, member, external read, capability, memberships list, entitlements, self profile, structure view/overview, workbench member/capability, post-licence overview, withdraw, establishment target | unchanged |
| membership revoked | return filing | no access |
| membership expired (still approved) | return filing, entitlements, structure view/overview, workbench member/capability, post-licence overview, withdraw, establishment target | no access |
| membership future-dated | filing, member, external read, capability, entitlements, self profile, structure, workbench, post-licence overview, withdraw, establishment target | no access |
| no link or membership | no access | no access |
| officer (unscoped and scoped), Super Administrator | - | identical before and after on all 27 checks and 8 rules |

Read rules (8):

| Rule | Row level, as the signed-in user | Rule expression |
|---|---|---|
| prudential action responses / events | staff with link: visible in every link state before; after only with a current link | same |
| legacy supervisory plans / plan actions | staff with link: visible when active, expired, future before; after only current | same |
| regulated establishments / events | member: visible when current, expired, future before; after only current | same |
| post-licence acknowledgements / effect ledger | a member who is not the applicant sees no row in any state, before or after (the application itself is not visible to them); staff unchanged | visible when current, expired, future before; after only current |

Licence-certificate file rule: compiles; expression measured - expired-but-flagged link and future-dated link
pass today and are refused after; active unchanged. Not exercised through an actual file download (needs a
signed-in session).

Still open for S16: it is not applied; the rollback file has not been executed as a file (its text equals live
by fingerprint); three display/readiness routines stay date-blind (`onboarding_journey_context`,
`onboarding_request_membership_by_token`, `onboarding_registration_handoff_ready`), as recorded earlier.

## 3. DEF-E4-24 complaint attachments - PREPARED, TESTED, NOT APPLIED
Finding confirmed by measurement: the routine fails with "invalid input value for enum app_role: staff" for
EVERY signed-in caller, the complainant included (not only for non-complainants as first recorded).
Second finding while testing the first draft of the correction: the authorization test was not null-safe. For a
complaint with no complainant account and no investigator, internal staff WITHOUT complaint permission were let
through (the check became "undecided"). The final text is null-safe; this was re-tested.

Files: `sql/v7/def-e4-24-complaint-attachments.standalone.sql` (on today's live text, body c78b24e8...) and
`.after-s16.sql` (S16 version plus correction, body cdfda0a1...), each with rollback. Apply exactly one:
standalone if approved before S16 (S16's statement for this routine must then be regenerated), after-s16 otherwise.

| Caller | Result (final text) |
|---|---|
| complainant | allowed |
| visitor not signed in | refused (AUTH_REQUIRED); signed-out role cannot call the routine at all |
| unrelated applicant | refused |
| staff without complaint permission (Security Administrator, analyst), complaint with no complainant/investigator | refused |
| staff with complaint edit in scope (Licensing Supervisor) | allowed |
| staff without permission who is the investigator / who captured the complaint | allowed / allowed; other staff refused |
| institution user (after-s16 text): no link, ended, expired, future | refused |
| institution user with a current link | allowed |

Unchanged and flagged for owner decision: the legacy "admin" role is still accepted without scope (existing rule).
File ownership, quarantine and already-linked checks are unchanged.

## 4. DEF-E3-46b correspondence - screen fixed, routine change PREPARED, NOT APPLIED
- Screen (done): "Delivery evidence" on the staff thread page and the institution page now describes a received
  message as "Received <date>", with no "Sent" and no "Delivery not confirmed" line. Rule in one place
  (`deliveryEvidenceView`), 4 tests pass. It takes effect once the routine supplies the direction.
- Routine (for approval): `sql/v7/def-e3-46b-correspondence-direction.sql` / `.rollback.sql` - adds `direction`
  and `received_at` to each delivery-evidence item; nothing removed; authorization untouched. Not run.
- Browser retest queued (needs a QA analyst or officer session).

## 5. Navigation-icon CI failure - cause found, fix PREPARED, NOT APPLIED
Cause: one seeded menu row (`nav_sup_portfolio_intelligence`, September migration) uses the icon name
"ChartNetwork", which is not in the approved catalogue; the sidebar shows the fallback icon. The check is
correct and was not changed. Fix for approval: `sql/v7/nav-icon-portfolio-intelligence.sql` (one row, icon set
to the approved "Network") with rollback.

## 6. Conduct Analyst - identified, nothing assigned
Best existing account: `qa-e4-analyst@qa.olras.invalid` (active; legacy role analyst; canonical role Licensing
Analyst; no regulator). It holds none of the three signal permissions (manage complaints, run conduct analytics,
manage monitoring rules) and no market-conduct view. Needed: the existing canonical role "Conduct Analyst" (or
"Analyst") and a regulator assignment covering the test institution's regulator and sector - the signal command
checks regulatory scope for "manage complaints". Maker-checker: it must not also be the approver of the same
conduct item; QA approver and QA supervisor hold no conduct permission today, so a second conduct identity
(for example the QA supervisor with "Conduct Supervisor") is needed for approval steps. It currently has
complaint edit, so it must not both raise and decide the same complaint. The four `qa-e1-*` staff accounts are
disabled and are not candidates. Password reset still required.

## 7. QA sign-in
Named-account sign-in to `qa-e4-officer@qa.olras.invalid` attempted at 11:49 UTC: refused - only a workspace
admin or owner can open a session as a named account. The other two available methods are the requesting
person's own account (not permitted by instruction) and a new temporary test user (a replacement account, not
permitted). So the existing preview sign-in cannot be used for QA accounts until a workspace admin/owner runs
this conversation or the QA passwords are reset for ordinary sign-in. Functional cases executed: 0.

## Note on saved test statements
`tests/s16-run4-and-def-e4-24.sql` is the statement run at 11:46 UTC and contains the FIRST draft of the
DEF-E4-24 correction (not null-safe). The three follow-up statements (staff without permission; null-safe
re-test on the live text, body c78b24e8...; null-safe text on the S16 version, body cdfda0a1...) were run
inline and are reproducible from `tests/s16-run4.template.sql` with the final replacement text in
`sql/v7/def-e4-24-*.sql`. Their printed results are in section 3.

## 8. Regression (11:50-11:55 UTC, after the correspondence screen change)
Full suite: 2,095 passed / 0 failed (234 files; 4 new tests). Build check: OK. No assertion removed or weakened.
Navigation-icon check: still fails on the one menu row (fix awaits approval). Database-backed CI checks (pgTAP,
psql verifiers) not run - they need a local database reset that is not available here. Lint debt untouched.
