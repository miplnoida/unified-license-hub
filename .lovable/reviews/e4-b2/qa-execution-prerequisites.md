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
