# QA execution prerequisites (owner decisions of 2 Dec 2026 13:44 UTC)

Read-only findings and owner steps. Nothing here has been applied by the agent.

## Staff accounts (read 13:50 UTC)

| Account | Regulator | Active roles | Temporary password | Ever signed in |
|---|---|---|---|---|
| qa-e4-admin | none | 1 (Security Administrator) | no | yes |
| qa-e4-officer | none | 1 | yes | no |
| qa-e4-analyst | none | 1 | yes | no |
| qa-e4-supervisor | none | 1 | yes | no |
| qa-e4-approver | none | 1 | yes | no |

The matrix in `qa-assignment-matrix.md` is approved in principle; assignments and password resets are done by the owner through the application.

## Synthetic institution

- QA-E3 Registration Applicant Ltd, QA-B1 Sector, active; licence LIC-2026-000168 active.
- No portal users, no rows in either membership store, no assigned officer or supervisor.
- Applicant of record: qa-e3-reg1 (sign-in disabled at the earlier cleanup).

## Institution-side accounts

| Account | Kind | State | Institution | Usable for |
|---|---|---|---|---|
| qa-e3-reg1 | registration applicant | sign-in disabled | QA-E3 Registration Applicant Ltd (applicant of record, no membership) | nothing until re-enabled by the owner |
| qa-s12-prelicence | pre-licensee | active | none | pre-licence portal, boundary refusals (T07-07) |
| qa-s12-probe-1 to 4 | applicants | active | none | new application, fee and simulated payment, applicant-side negatives |
| qa-e3-applicant | applicant | inactive, sign-in disabled | none | nothing |

First-time Primary User versus replacement: the QA institution has no Primary User, so giving it one is first-time provisioning (Licence Holders, the institution, Web Users, "Create Primary User"). The hold (`S16_NOT_READY`) applies only where an existing Primary User would change. Replacement, Apex Commercial Bank and the pending request stay untouched. Owner choice (2 Dec 2026): re-enable qa-e3-reg1 as the first Primary User, no new account.

Read-only finding on that choice (2 Dec 2026, no change made):
- qa-e3-reg1 is a pre-licence registration account only (row in `pre_license_users`, status active; no `profiles` row, no role, no membership). Its sign-in is blocked at the sign-in service (`banned_until` 2126-12-01).
- No application screen re-enables it: User Management and Manage Web Users list staff/licensee profiles only, so the account never appears there.
- No application screen attaches an existing account to an institution as Primary User: Web Users "Create Primary User" (`create-web-user`) always creates a new sign-in and would refuse this email as already registered.
- The choice therefore cannot be carried out through a normal browser workflow. It would need a direct backend change (lift the sign-in block, create the profile, role and Primary membership by hand), which is outside the standing safeguards and was not done.
- Institution portal, returns filing and post-licence journeys keep waiting. Second owner choice (2 Dec 2026, 13:53 UTC): one new QA portal account through the normal Web Users screen, QA institution only, QA address, no email.

Attempt as qa-e4-admin (browser, EV-E4-22): `/admin/licensees/c25f633d-2b01-4e80-9b7d-0aa5a48c6402` shows "Access Denied". The QA administrator has no Licence Holders access and no regulator, so the server would also refuse the institution as outside scope. Expected behaviour, not a defect. Nothing was submitted; no account, membership or notice was created.

Owner steps (Super Administrator, or an account with Licence Holders access, user creation rights and QA-B1 cover):
1. Licence Holders, open "QA-E3 Registration Applicant Ltd", tab "Web Users". It should read "No web users linked to this entity."
2. "Create Primary User": Title Ms., First Name Marcia, Last Name Joseph, Email qa-e3-primary@qa.olras.invalid, Username qa-e3-primary, Position Compliance Manager.
3. Confirm. The address matches the QA pattern, so the credentials email is withheld and nothing leaves the system.
4. Set a temporary password with the row action "Reset Password", then sign in as that account in the preview so the institution journeys can run.
Do not touch any other institution, Apex Commercial Bank or the pending Primary User request.

## Fees: steps for an existing authorised administrator (`/admin/fees`, header regulator QA-B1 Regulator)

1. Confirm "QA-B1 Application Fee" (Category scope; QA-B1 Sector / Sub-Sector / Category; QA-B1 Form; Application Fee; XCD 10.00) is Active. No change.
2. Add fee: same scope and form; Fee Name "QA-B1 Licence Fee"; Fee Type "License Fee"; Currency XCD; Amount 25.00; Active on.
3. Add fee: same scope and form; Fee Name "QA-B1 Application Fee USD"; Fee Type "Application Fee"; Currency USD; Amount 5.00; Active off (on only during the multi-currency case).
4. Leave every non-QA fee, fee type and rule untouched.

No fee role is given to any QA account. Runs on the existing fee with simulated payment only: T08-01-A/B/C, T08-02-A/B/C. Needs steps 2-3 or a finance reviewer screen: T08-03, T08-04, T08-05 (real permission need checked when officer and supervisor sessions exist).

## QA-B2

Not needed to start. Steps unchanged in `../e4-b1/owner-actions-qa-b2.md` (Files: `OLRAS_E4_B1_QA-B2_Owner_Actions.md`). Cross-regulator cases wait for it.

## Configuration isolation

- Only records named QA-B1 or QA-E3/E4 are created or changed.
- Not touched: Branding, Security and other shared settings, genuine master data, existing workflows, existing notification templates, subscription package.
- Needs separate approval before running: publishing a workflow or form that is not QA-scoped; editing a shared notification template or event; changing master data types used by genuine forms; activating any scheduler; changing the subscription package (T19-03).

## QA-B1 post-licence services and returns: normal-screen steps (prepared 2 Dec 2026, not applied)

Findings (read-only): QA-B1 Sub-Sector has one service, "QA-B1 Service Edited", status inactive, and no post-licence form linked to it. The QA sector has no return definition and no obligation rule, so QA-E3 has 0 obligations. qa-e4-admin cannot open the form or return setup pages (Access Denied), so these steps need an account that already holds configuration rights (matrix: Regulatory Data Administrator / Workflow Administrator), with QA-B1 selected as the active regulator and sector throughout. Field names below follow the route and data structure; confirm the exact labels on screen.

### A. Post-licence services (renewal, variation, surrender)
1. Administration, Master configuration, Services (`/admin/masters/services`), Services tab. Filter to QA-B1 Sector / QA-B1 Sub-Sector.
2. Add three services under QA-B1 Sub-Sector, status Active: "QA-B1 Licence Renewal", "QA-B1 Licence Variation", "QA-B1 Voluntary Surrender". Leave "QA-B1 Service Edited" as it is.
3. Administration, Form Management, Post-License tab (`/admin/forms?tab=post_license`). For each service create one post-licence form scoped to QA-B1 Sector / QA-B1 Sub-Sector and that service (copy the fields of an existing renewal, variation and surrender form rather than editing the original), then publish it.
4. Check on Administration, Service completeness (`/admin/service-completeness`) that the three QA-B1 services show forms, workflow and fee as complete. Use the existing QA-B1 workflow; the existing QA-B1 Application Fee (XCD 10.00) is the only fee, so add a QA-B1 fee item at `/admin/fees` only if a case needs a renewal or variation fee.
5. Result to expect: the Primary User's "New Post-License Application" page lists the three services for LIC-2026-000168.

Not to be touched: services, forms, workflows or fees of any genuine sector.

### B. Returns for the QA sector
1. Administration, Returns & Prudential, Return Types (`/admin/returns/types`): add "QA-B1 Quarterly Prudential Return".
2. Return Configurations (`/admin/returns/configurations`): one configuration for that type, regulator QA-B1, frequency Quarterly, due 30 days after period end, declaration required, with one QA-B1 return form attached (copy of an existing quarterly form, QA-B1 scope).
3. Cut-off and Due Dates (`/admin/returns/cutoff`, `/admin/returns/due-dates`): period Q4 2026 (1 Oct to 31 Dec 2026), due 30 Jan 2027; add one already-open period (Q3 2026, due date in the future) so a filing can be started now.
4. Validations (`/admin/returns/validations`): one required-field rule and one arithmetic rule (total = sum of parts) on the QA-B1 form.
5. Reporting obligations (`/returns/configuration`, which opens Regulatory Data Model, Reporting): one obligation rule linking the return to QA-B1 Sector, "requires active licence" on. Then on Returns, Obligations (`/returns/obligations`) confirm QA-E3 Registration Applicant Ltd shows the obligation.
6. Result to expect: the Primary User's "New Return" lists the QA-B1 return and the obligations calendar shows the period.

Cannot be isolated, needs separate approval before use: late-fee tiers, shared return notification templates, and the schedule/sweep that generates periods and reminders (scheduler stays off; periods are added by hand as in step 3).
