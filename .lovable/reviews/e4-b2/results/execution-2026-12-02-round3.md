# Execution record - 2 Dec 2026, round 3 (12:10-12:45 UTC)

Owner approval: uploaded note "Approve the six items in consolidated-approval-v5" (12:04 UTC) and message of 12:08 UTC; plan approved 12:10 UTC.
Shared Cloud database (preview and test server). No email sent, nothing published, no account created, no Primary User changed, pending Primary User change request (06f441fd) still SUBMITTED, migration 0046 not rolled back, "Assign Primary User" still held by no role.

## Applied changes

| # | Item | Migration / action | Statement file | Rollback file | Read-back |
|---|---|---|---|---|---|
| 1 | Primary User hold | `drizzle/migrations/0047_s16_containment_primary_user_replacement.sql` | `sql/v7/s16-containment-primary-user-replacement.sql` | `.rollback.sql` | precheck: 3 live routines = rollback file (980bbbd1, d345fa4b, 5fc67a42); after: 6b265830, 7cecefae, efce14d1 = statement file; migration file identical to statement file |
| 2 | S16 institution access integrity | `0048`-`0051` (the reviewed file split in four in file order, no text changed) | `sql/v5/s16-institution-access-integrity.sql` | `.rollback.sql` | precheck: 26 of 26 live routines = rollback file, 7 of 8 read rules matched by fingerprint (the eighth is the last in the file, my extraction over-ran; text compared by the rule check below); after: 28 of 28 routine fingerprints = statement file; all 8 read rules contain the shared rule |
| 3 | S16b licence-certificate file rule | `0052_s16b_certificate_storage.sql` | `sql/v5/s16b-certificate-storage.sql` | `.rollback.sql` | precheck 56d6a550 = rollback file; after: rule contains `entity_link_current` |
| 4 | DEF-E4-24 scoped correction | `0054_def_e4_24_complaint_attachments_scoped.sql` | `sql/v7/def-e4-24-complaint-attachments.scoped.sql` | `.scoped.rollback.sql` (S16 version, 818d13a1) | after: 70e23fe1 = statement file = fingerprint measured in the cancelled test |
| 5 | DEF-E3-46b correspondence direction | `0053_def_e3_46b_correspondence_direction.sql` | `sql/v7/def-e3-46b-correspondence-direction.sql` | `.rollback.sql` | precheck 7f4413e7 = rollback file; after 657ff606 = statement file |
| 6 | Menu icon | one-row data change | `sql/v7/nav-icon-portfolio-intelligence.sql` | `.rollback.sql` | row now `Network`; `validate-nav-icons` passes (257 items) |
| 7 | DEF-E4-26 account creation | backend function `create-web-user` redeployed (source sha 7092a66b...) | `supabase/functions/create-web-user/index.ts`, `primaryUserRule.ts` | previous commit of those two files | signed-out call: 401 (function starts and still refuses unauthenticated callers) |

The earlier variants `def-e4-24-...after-s16.sql` and `...standalone.sql` are superseded and were not applied.
Rollback executability: the S16, hold, DEF-E3-46b and DEF-E4-24 rollback files are the exact text that was live immediately before each change (fingerprints above), so they are text the database had already accepted. They were not run.

## Post-deployment S16 verification (12:17 UTC, cancelled statement, `tests/s16-post-deploy-matrix.sql`)

Synthetic QA applicant on QA-E3 Registration Applicant Ltd, 29 measures per state (27 routines / calls, old and new certificate expression).

| State | Result |
|---|---|
| no link, no membership | baseline `000000000000000x0x00x0xxx0e00` |
| link active | access through every link-based routine (`010111010111000x0x00x0xxx0e11`) |
| link ended | = baseline |
| link expired by date, still flagged active | = baseline, and certificate: old expression 1, new rule 0 |
| link future-dated | = baseline, and certificate: old expression 1, new rule 0 |
| membership current | access through every membership-based routine (`0000111110000101111111exx0e00`) |
| membership revoked / expired / future-dated | = baseline |
| officer (unscoped and scoped), synthetic Super Administrator | staff reads work (`011000000000101x110011e1x0e00`, Super Administrator `1111110000001011110011e1x0e00`), read rules 1/3/0/0/1/1/0/0 |

Errors reported by the harness are fixture-related only (23: no licence on the fixture application; 27: no complaint for the institution; two fixtures refused by existing guards: legacy planning retired, establishment insert forbidden).
Not measured live: read rules for an institution user with current access (the harness cannot reach them as an applicant; the earlier cancelled run 4 measured them on the same text), and an actual certificate download (needs a QA session).
Result: S16 post-deployment checks PASS for the 26 routines; certificate download check outstanding.

## DEF-E4-24 authorization test (12:24 UTC, cancelled statement, `tests/def-e4-24-scoped-run.sql`)

Before: complainant and administrator both fail with `invalid input value for enum app_role: "staff"`.
After (body 70e23fe1, anon cannot call):

| Caller | Result |
|---|---|
| complainant | allowed |
| signed-out | refused |
| unrelated applicant | refused |
| institution user, current link only | refused |
| institution user, current link + open information request to that institution | allowed |
| institution user, ended link + open request | refused |
| institution user, link to another institution | refused |
| institution user, link + closed request | refused |
| officer with complaint edit, no regulator | refused |
| officer, other regulator | refused |
| officer, complaint's regulator | allowed |
| staff without complaint permission, in scope | refused |
| same, assigned as investigator | refused (no complaint view permission) |
| assigned analyst, no regulator / other regulator | refused / refused |
| assigned analyst, complaint's regulator | allowed |
| legacy "admin" role, no regulator / other regulator | refused / refused |
| complaint with no regulator and no institution: capturing officer / other staff / legacy admin | allowed / refused / refused |
| synthetic Super Administrator | allowed (both complaints) |

No fixture left behind (0 rows). The first run stopped at the fixture step (the complaint safeguards refused an unauthenticated information-request insert); the second run created it under a synthetic Super Administrator inside the same cancelled statement.
Observation: no complaint record has a confidentiality flag and no complaint has a complainant account (26 of 26), so "confidential" is enforced as "institution membership alone never qualifies".
Effect to know: QA staff have no regulator, so staff attachment to a regulator-bound complaint is refused for them until a regulator is assigned.

## DEF-E4-26 - one active Primary User per institution

Verified by reading the live definitions, indexes and data (no account was created to reproduce it):

| Path | Finding |
|---|---|
| Institution link store | already limited to one active Primary link per institution (`uniq_active_primary_per_entity`) |
| Membership store | no such limit; one institution (Apex Commercial Bank) has two approved Primary memberships today - left untouched |
| Account creation (`create-web-user`) | DEFECT CONFIRMED in code: it wrote the Primary membership first, then the link; the link was refused by the index, and the account, profile label and approved Primary membership stayed. FIXED and deployed: refuses before creating the account, writes the link first, removes the account if provisioning fails. |
| Membership request + approval (`entity_membership_request` / `entity_membership_approve`) | GAP: a Primary role can be requested and approved while another Primary exists. Needs the database rule below. |
| Portal access request (add user / change role) | already refuses the Primary role |
| Direct assignment and approved Primary User change | go through the shared replacement routine; currently held |
| Licence approval (`approve-pre-licensee`) | first-time path; sets the Primary label without looking for an existing Primary User. Not changed. |

Proposed database rule (NOT applied, needs approval): `sql/v8/def-e4-26-single-primary-membership.sql` / `.rollback.sql`. Cancelled test 12:33 UTC: first-time Primary allowed; second Primary refused; Secondary allowed; Secondary changed to Primary refused; Primary request allowed while pending, its approval refused; unrelated edit of the holder allowed; the existing two-Primary institution editable (2 rows); inside the replacement routine allowed.
Companion change needed when the hold is lifted: the request-approval routine writes the incoming Primary membership before calling the shared routine, which this rule would refuse; that write must move inside the shared routine's flag. To be included in the hold-lift package.
Rule tests: `src/test/security/singlePrimaryUser.test.ts` (5). Screen: Manage Web Users refuses a second Primary before calling the backend.
The Primary User hold stays on (owner condition): DEF-E4-26 is contained on account creation only.

## QA access and Conduct Analyst

Named QA sign-in (QA Officer) tried once at 12:25 UTC: refused, only a workspace admin or owner can open a named account. Not retried. Functional cases executed: 0.

Conduct Analyst (nothing assigned):
- `qa-e4-analyst@qa.olras.invalid` is active, holds "Licensing Analyst" (application, complaint create/edit/view, complaint type, licensing, onboarding), no regulator. "Conduct Analyst" adds conduct view/edit/analytics, investigation workspace and complaint triage/assign/investigate. Neither role holds an approval permission, so the pair creates no maker-checker conflict; the analyst will however also see licensing work.
- Steps (Super Administrator or user administrator covering the regulator): Admin > Role Management > Users (People & Access) > open `qa-e4-analyst@qa.olras.invalid` > Roles > add "Conduct Analyst" > Save Roles; then on the same account set Regulator = "Saint Lucia Financial Services Regulatory Authority" (3 of the 4 conduct alerts belong to it; the fourth has no regulator and stays Super-Administrator-only).
- Separate approval identity: `qa-e4-supervisor@qa.olras.invalid` (active, "Licensing Supervisor", no regulator). It needs "Conduct Supervisor" (holds conduct approve) and the same regulator. `qa-e4-approver` is not suitable: it carries the legacy administrator role.

## Not done

- S7: not completed this round. Final statements, the 58 screen readers, authorization tests and rollback remain.
- Lifting the Primary User hold: waits on DEF-E4-26 database rule approval and the certificate download check.
- Browser retests (DEF-E3-46b, DEF-E3-49, DEF-E3-67, DEF-E4-24, certificate download): need a QA session.

## Regression

- Full regression 12:28-12:33 UTC: 2,100 of 2,100 tests in 235 files passed.
- Build check after the last source change: OK (typecheck included in the platform build entry, 12:31 UTC).
- CI checks run here: RBAC parity, no alias namespaces, centralized authorization, atomic authorization, navigation icons (now passing), runtime ownership, traceability - all exit 0.
- Not run here: lint (historical debt, unchanged), the database-backed pgTAP checks, and the RBAC disposition/catalogue steps that were not re-run this round.
