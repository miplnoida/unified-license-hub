# Mandatory checks before accepting "Multi Sector Multi Regulator"

**Status now: HOLD.** Your approved instructions are included. Everything that needs no changes is done, including the staff configuration recommendation. The checks below start on approval.

| Gate | Result so far |
|---|---|
| 1–2. Seven missing app changes and all 63 draft changes together | **Passed** |
| 3. Upgrade and rollback on filled data | To do |
| 4. Licence, renewal, suspension, revocation, final approval, post-licence | Rules compared with the app: only the responsibility check was added. Still to exercise |
| 5. Regulator, sector, officer and independent-approval checks | To do |
| 6. AML/CFT unchanged | One officer list to correct if confirmed. None of the app's 25 AML/CFT plans has activities, so nobody is affected today |
| 7. Full tests, build, typecheck, independent review | To do |
| 8. Data, ownership, configuration, permissions kept | Structure passed; data proof comes with gate 3 |
| 9. Staff impact and recommendation | **Ready below; needs your decision** |
| 10. No test accounts or records reach the app | Database changes passed; code and setup files to do |

## Staff configuration recommendation (live app, read-only)

After acceptance, an officer with no regulator and no responsibility sees no applications. Only five active staff accounts are real; two are Super Admins and keep everything.

| Officer | Role | Regulator today | Applications | Licences | Recommendation |
|---|---|---|---|---|---|
| Anisha Thakur | Licensing Supervisor | International Bank Regulators | 110 → 3 | 129 → 1 | Best fit for Saint Lucia: can decide applications and licences |
| Aarti Saraswat | Licensing Analyst | none | 110 → 0 | no access today | Saint Lucia, as the second licensing officer for applications |
| Isha Chaudhary | Demo role (view only) | none | no access today | 129 → 0 | Saint Lucia only if she still needs access |

**Records only Super Admins could work on, unless Saint Lucia officers are set:** 76 applications, 64 licences, 102 returns, 31 examinations, 22 complaints, 23 Fit & Proper cases, 18 findings, 4 supervision plans.

- **Roles still missing at Saint Lucia:** no real officer holds a returns-review, examination, prudential, or Fit & Proper supervisor role. Someone must be named, or Super Admins keep this work.
- **Renewals need two officers.** Only Anisha and the Super Admins can act on licences, so a Super Admin would be the second person.
- **Records with no regulator that can be worked out:** 5 complaints, 36 Fit & Proper cases, 1 intervention, 1 institution (Global Money Services Ltd.).
- **The 40 licences with unresolved ownership are not real.** All belong to the test institution "Certification - Pre-Licensee", and none has a linked application. Leave them with Super Admins; no real institution is affected.
- **Other regulators with no real officer:** ABC Prudential Authority (19 licences) and Apex Commercial Bank Regulatory Authority (8 applications).

## Administrator steps

These use the screens in the live app today. A Super Admin does them before acceptance.

1. Open **Internal Access Control → Employee Management** and find the officer.
2. Open the row menu, choose **Edit profile**, then set **Regulator** to Saint Lucia Financial Services Regulatory Authority.
3. Press **Save Changes** and check the Regulator column. This also limits that officer's Fit & Proper records to that regulator straight away.
4. Repeat for each officer you approve.

Setting only the regulator covers all its sectors. Changing Anisha's regulator removes her International Bank Regulators cover. To cover both, use **Operating Structure → People & Responsibilities** and record a responsibility for each regulator. Do that after acceptance.

**Your decision:** confirm these officers, or name others. I won't change any live record.
