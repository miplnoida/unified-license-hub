# OLRAS E4 - consolidated execution approval (v4, 2 Dec 2026)

Nothing below is applied or deployed, except S1 and S5 (applied earlier, verified). Every item can be
approved or rejected on its own. Statements and undo files: `.lovable/reviews/e4-b2/sql/v3/`. Proposed
backend functions (full file + difference against the live one): `.lovable/reviews/e4-b2/proposed/`.
Test evidence: `.lovable/reviews/e4-b2/results/`. The preview and the test server share one database,
so an approved database item takes effect on both at once.

Owner decisions built in: strict regulator scope; an institution is in an officer's scope only when
the officer is assigned to ALL of its regulators (active, in date), otherwise Super Administrator only;
role assignment and removal use the dedicated **assign role** permission.

## Role-assignment permission (verified facts)

| Key | Meaning | Roles holding it today | Checked by |
|---|---|---|---|
| `role_management.assign_role` | assign / remove roles on accounts | Security Administrator | nothing live today; S2 makes it the only key for role assignment |
| `role_management.assign` | retired alias ("Legacy alias for role assignment") | none | live account command (with edit-accounts as an alternative); removed from every check by S2 |
| `role_management.assign_permissions` | edit what a role contains | Security Administrator | role editor and its save command; unchanged |

No account or role receives a new permission. After S2 a holder of edit-accounts without **assign role**
(for example the System Administrator role) can no longer change roles; Super Administrators can.
A test (`roleAssignmentPermissionKey.test.ts`) fails if any screen, backend function or the S2 package
checks a different key.

## Items

| # | Item | Defect | Exact change | Undo | Depends on | Compiled / tested | Decision |
|---|---|---|---|---|---|---|---|
| 1 | **S12 public sign-up** (Critical) | DEF-E4-11 | Step 1: deploy `proposed/s12/create-web-user.index.ts` and `proposed/s12/approve-pre-licensee.index.ts`. Step 2: `sql/v3/s12-signup-trigger.sql` | `s12-signup-trigger.rollback.sql`, redeploy current functions | functions first | 11 role-resolution cases in a cancelled test; functions type-check; no real sign-up run | [ ] approve [ ] reject |
| 2 | **S2 role authority** | DEF-E4-01/02/12 | `sql/v3/s2-role-authority.sql` (68 statements) | `s2-role-authority.rollback.sql` (restores the S1 trigger) | S1 | full compile + 28 checks earlier; changed statements re-compiled today + multi-regulator + key checks | [ ] [ ] |
| 3 | S3 account creation | DEF-E4-01 | `proposed/create-web-user.index.ts` | redeploy current | item 2, together | type-check only | [ ] [ ] |
| 4 | S4 reset / status / edit / delete | DEF-E4-02 | `proposed/toggle-user-status.index.ts`, `proposed/manage-web-user.index.ts` | redeploy current | item 2, together | type-check only | [ ] [ ] |
| 5 | S13 Primary User assignment scope | S1 review | `sql/v3/s13-assign-primary-user-scope.sql` | `.rollback.sql` | item 2 | compiled + multi-regulator scenarios today | [ ] [ ] |
| 6 | S6 portal access requests | DEF-E4-06 | `sql/v3/s6-entity-access-request-authority.sql` (17 statements) | `.rollback.sql` | none (carries its own copy of the 4 scope routines) | full compile + 11 checks earlier; authority rule re-compiled + multi-regulator today | [ ] [ ] |
| 7 | S7 scoped account visibility | DEF-E4-03 | `sql/v3/s7-profiles-read-for-user-admins.sql` | `.rollback.sql` | item 2; regulators assigned to administrators first | compiled + scenarios today | [ ] [ ] |
| 8 | S11 receipt issue authority | DEF-E4-07 | `sql/v3/s11-receipt-issue.sql` | `.rollback.sql` | none | compiled today; behaviour not exercised (no payment journey) | [ ] [ ] |
| 9 | S10 internal overdue notices in-app only | DEF-E4-04 | `sql/v3/s10-overdue-in-app-only.sql` (one settings row) | `.rollback.sql` | none | ran in a cancelled test today | [ ] [ ] |
| 10 | S15 Security Events for "view security" | DEF-E4-16 | `sql/v3/s15-security-events-read.sql` | `.rollback.sql` | none | compiled today; screen not re-tested | [ ] [ ] |
| 11 | DEF-E4-15 profile changes logged | DEF-E4-15 | `sql/v3/def-e4-15-profile-change-audit.sql` | `.rollback.sql` | none | compiled + behaviour test today | [ ] [ ] |
| 12 | S9 correspondence source access + recipient binding | DEF-E3-84 | `proposed/send-correspondence.index.ts` | redeploy current | none | type-check only | [ ] [ ] |
| 13 | S14 QA-origin in-app notices only to QA identities | DEF-E4-13 | `proposed/dispatch-notification-event.index.ts` | redeploy current | none | type-check only | [ ] [ ] |
| 14 | Flagged test Super Administrator: remove authority | DEF-E4-17 context | `sql/v3/flagged-superadmin-removal.sql` (one legacy role row) | `.rollback.sql` | best after item 13 | not run; snapshot in `results/flagged-superadmin-snapshot.md` | [ ] [ ] |

Suggested order: 1 -> 2+3+4 -> 5 -> 6 -> 11 -> 8 -> 9 -> 10 -> 12 -> 13 -> 14 -> (regulators assigned by a Super Administrator) -> 7.

## Impact and checks per item

**1. S12.** A public sign-up can only become an applicant or pre-licence registrant, whatever the request
says; role and account type from sign-up details are honoured only for accounts created by the two
account-administration functions, which set a server-only mark users cannot set or edit. The bootstrap
Super Administrator address rule is removed (it is inert today: no address is configured). Existing
accounts are untouched. After execution: one refusal request (sign-up asking for a staff role with a
`@qa.olras.invalid` address) must produce an applicant profile - this creates one synthetic account and
needs your approval with the item; then the admin-created account journey in the browser.

**2-4. S2/S3/S4.** Role assignment needs **assign role**; edit-accounts no longer substitutes. Protected
roles (Super Admin, built-in admin/developer level, any role that can administer accounts or roles) and
protected accounts are Super-Administrator-only. Nobody can act on their own account's roles. Direct
writes to the role lists, role-content edits that create administration power and portfolio self-grants
are refused. The last operational Super Administrator cannot be removed through any path (one shared
lock). Operational effect today: only 1 of 64 accounts has a regulator and no account administrator
has a regulator assignment, so after S2 the System Administrator, Security Administrator and QA
administrator can manage no account until a Super Administrator assigns them regulators. Super
Administrators are unaffected. Screen change that should go with S2 (not made yet): hide "Save Roles"
from users without **assign role**; today the server would refuse them anyway after S2.

**5. S13.** A built-in administrator who is not a Super Administrator can assign a Primary User only for
an institution all of whose regulators are in their scope, and never for a staff or protected account.
The earlier draft used the institution's lead-officer field as if it were a regulator; that is corrected.

**6. S6.** One fail-closed authority rule for review and decision: permission, institution exists,
all-regulators scope, the officer is not a member of the institution, requester / reviewer / decider
are different people, role matches the request type, staff cannot become institution users.

**7. S7.** Adds one read rule: a holder of "view accounts" sees an account only inside their scope
(institution account: all its regulators; staff account: the account's regulators). It removes nothing.
Finding to decide separately: the existing rule "Internal staff can read profiles for triage" already
lets every member of staff with a built-in level read every profile; S7 cannot narrow that. Narrowing
it would affect name look-ups across the system and is not proposed here.

**8. S11.** Viewing a payment no longer issues a receipt; allowed: the payer, finance staff with fee
edit, Super Administrator. Reading an existing receipt is unchanged.

**9. S10.** The internal "prudential action overdue" notice stops queueing email (782 of the 800
undelivered rows are this event). Existing rows are not touched or retried.

**10. S15.** Holders of "view security" can read the Security Events list (888 events exist; the
Security Administrator sees none today). External users stay refused.

**11. DEF-E4-15.** Every real profile change writes one activity-log entry: who, whose profile, which
fields, old and new values. The profile holds no password or secret. No-difference saves write nothing.
If the entry cannot be written the change is refused. Note: once applied, administrative profile edits
by backend functions are logged with actor "system" unless the function passes the caller.

**12. S9 / 13. S14.** Unchanged from the earlier review; proposed functions type-check like the live ones.

**14. Flagged account.** `agent-test+ffde361b@example.com`: created by earlier automated QA, blocked
until 2126, never signed in, no sessions. Removal deletes its one legacy Super Administrator row only;
account, block, applicant role, profile and history stay. Side effects: one role-change audit entry and
one queued in-app notice (hence after S14). Expected: exactly 1 row removed.

## Multi-regulator verification - EXECUTED in a cancelled test (not through the browser)

Full table: `results/multi-regulator-and-compile-v3.md`.

| Scenario | Result |
|---|---|
| Officer assigned to only Regulator A | REFUSED (edit, assign roles, access-request review, Primary User, list visibility) |
| Officer assigned to only Regulator B | REFUSED |
| Officer assigned to both | allowed with the required permission |
| A + expired B / A + future-dated B | REFUSED |
| Both active + an expired third assignment | allowed (remaining active scope is sufficient) |
| Officer without the operation permission, both regulators | REFUSED |
| Super Administrator | allowed (workflow controls still apply) |
| Holder of assign role: ordinary role / protected role / own account / Super Administrator account | allowed / REFUSED / REFUSED / REFUSED |

Not executed: the same scenarios as browser journeys (they need items 2, 5, 6, 7 applied, a real
two-regulator QA institution and QA officers with regulator assignments); two-session concurrency for
the last-Super-Administrator lock; a re-run of the 59 S2 and 12 S6 statements whose text has not
changed since their full compile.
