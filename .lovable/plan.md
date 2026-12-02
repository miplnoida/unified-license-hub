# Functional execution with the QA accounts

Your six decisions are recorded as given. This is the short working order plus the three items you asked for (fee steps, QA-B2 steps, institution-side accounts). Approving it switches me to execution; I then run cases with each account as soon as it can sign in.

## What I confirmed today (read-only)

- Officer, analyst, supervisor and approver have never signed in and still have no regulator or added roles. Only qa-e4-admin is usable right now.
- One synthetic institution exists: QA-E3 Registration Applicant Ltd (QA-B1 Sector, active, licence LIC-2026-000168 active). It has no portal users, no memberships in either membership store, no assigned officer and no assigned supervisor.
- One active QA-only fee exists: QA-B1 Application Fee, 10.00 XCD. "QA-B1 Fee Edited" (1.00 XCD) and "QA-B1 Fee Type" are inactive.
- No QA-B2 regulator exists.

## Institution-side accounts

| Account | Kind | State | Institution | Usable for |
|---|---|---|---|---|
| qa-e3-reg1 | registration applicant of the QA institution | sign-in disabled at the earlier cleanup | QA-E3 Registration Applicant Ltd (applicant of record, no membership) | nothing until you re-enable it |
| qa-s12-prelicence | pre-licensee | active, signed in today | none | pre-licence portal, boundary refusals (T07-07) |
| qa-s12-probe-1 to 4 | applicants | active, signed in today | none (probe-2 carries the QA institution name only as text) | new application, fee and simulated payment, applicant-side negative cases |
| qa-e3-applicant | applicant | inactive, sign-in disabled | none | nothing |

First-time Primary User versus replacement:
- The QA institution has no Primary User, so giving it one is first-time provisioning. The hold only suspends changing an existing Primary User; first-time provisioning is not suspended and the one-Primary rule still applies.
- First-time provisioning is done on screen at Licence Holders, the QA institution, Web Users, "Create Primary User", by an officer with user creation rights who covers QA-B1. That screen creates a portal account, which conflicts with "no new QA accounts".
- Replacement stays on hold. Apex Commercial Bank and the pending request are not touched.

I need one decision from you on this (asked after approval, execution does not wait for it): either you re-enable qa-e3-reg1 and it is made the first Primary User, or you allow one portal account to be created through the normal screen for the QA institution only. Until then, licensee-portal, returns filing and post-licence steps are recorded as waiting, and applicant and pre-licensee steps run with the active accounts above.

## Fees: steps for an existing authorised administrator

No extra role is given to any QA account. An administrator who already has fee setup rights does this once at `/admin/fees`, with the header regulator set to QA-B1 Regulator:

1. Confirm "QA-B1 Application Fee" (Category scope, QA-B1 Sector / Sub-Sector / Category, QA-B1 Form, Application Fee, XCD 10.00) is Active. No change needed.
2. Add fee: same scope and form, Fee Name "QA-B1 Licence Fee", Fee Type "License Fee", Currency XCD, Amount 25.00, Active on.
3. Add fee: same scope and form, Fee Name "QA-B1 Application Fee USD", Fee Type "Application Fee", Currency USD, Amount 5.00, Active off (switched on only for the multi-currency case, then off again).
4. Leave every non-QA fee, fee type and rule untouched.

Cases that run without any of this (existing fee, simulated payment only): T08-01-A/B/C, T08-02-A/B/C. Cases that need steps 2 to 3 or a finance reviewer screen: T08-03 reconciliation, T08-04 waiver and refund, T08-05 arrears and multi-currency; I check each one's real permission need when the officer and supervisor sessions exist and list anything still missing once.

## QA-B2

Not needed to start. The existing instruction sheet is unchanged: `.lovable/reviews/e4-b1/owner-actions-qa-b2.md` (also in Files as `OLRAS_E4_B1_QA-B2_Owner_Actions.md`), steps 1 to 6: regulator QA-B2 Regulator (code QAB2), sector, sub-sector, category, form, fee, workflow. Cross-regulator cases wait for it; every single-regulator case proceeds on QA-B1.

## Configuration isolation rule I will follow

- Create or change only records named QA-B1 or QA-E3/E4 (forms, workflows, rules, fees, return definitions, templates created for the test).
- Not touched: Branding, Security and other shared settings, genuine master data, existing workflows, existing notification templates, subscription package.
- Operations that cannot be isolated and therefore are not run without your separate approval: publishing a workflow or form that is not QA-scoped, editing a shared notification template or event, changing master data types used by genuine forms, activating any scheduler, changing the subscription package (T19-03).

## Execution order

1. Now, with qa-e4-admin and the active applicant and pre-licensee accounts: applicant-side and pre-licence cases that need no staff step (T07-07 boundary, T08-01/02 applicant side, T04 applicant-side negatives), then remaining administration cases this account reaches.
2. Officer available: registration, application review, F&P initiation, correspondence (DEF-E3-46b), complaints (DEF-E4-24), examination and findings maker steps, certificate download, DEF-E3-80.
3. Analyst and supervisor available: Supervisory Plan create and lifecycle (DEF-E3-81), supervisory signal (DEF-E3-67), prudential assessment and approval, conduct maker-checker.
4. Approver available: decisions, issuance, committee, configuration checker steps.
5. Before each account's first case I read its effective permissions and regulator and refuse to proceed if it holds anything outside the approved matrix or reaches genuine records.
6. Partial cases first in every step; workbook, tracker and evidence updated every 10 to 15 cases; regression, typecheck and build at the end of each round; report gives actual PASS totals against 130.

## Safeguards unchanged

No real emails, publishing, real payments, scheduler activation, new QA accounts, Super Administrator use, genuine-account use, or Primary User replacement. Frozen cases, AML/FSRA/STR records, D2 and SEC-01 untouched. No PASS without browser verification.

## Technical details

- Institution: `licensees.id = c25f633d-2b01-4e80-9b7d-0aa5a48c6402`; no rows in `entity_user_memberships` or `entity_user_access`; `applicant_id` is qa-e3-reg1.
- Hold: `S16_NOT_READY` is returned only where an existing Primary User would change (migration 0047); DEF-E4-26 second-Primary trigger remains unapplied and is not needed for a first-time assignment on an institution with none.
- Applicant sessions are opened with the named-account sign-in; if that is refused for the current requester, I ask you to sign in to the preview as that account, once.
