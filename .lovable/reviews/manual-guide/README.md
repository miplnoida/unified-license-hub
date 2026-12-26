# Manual testing guide book - parked 26 Dec 2026

NOT WRITTEN YET: the Word guide. All source material is in `notes/`.

Done
- Sample upload files: 22 to accept, 7 to refuse (`notes/make_sample_files.py`), delivered as a ZIP in Files.
- QA-B1 responsibility added to staff test logins (`notes/access-added.json`). Remove after testing: Operating Structure > person > end each QA-B1 responsibility noted "Certification testing in QA-B1, 26-31 December 2026".
- Password of qa-e4-approver reset to the shared certification password.
- Aarti's and Anisha's approved settings saved.

Not done
- Registration and entity-resolution test logins have no QA-B1 responsibility (area not offered in the sector window; try Specific work).
- qa-e4 officer, supervisor and analyst received access but did not sign in with the shared password: fix or remove.
- Starting records: none created. A new-application draft APP-2026-002076 belongs to a real staff mailbox; do not use it.
- Module 10-14 screens for QA-B1 not walked end to end.

Defects confirmed in the running app (no code changed)
- GB-01 High: Inspector and Inspection Supervisor get Access Denied on Onsite Examinations and the examination schedule. dashboardRoutes.tsx wraps both lists in prudential_supervision; the database accepts inspection_management.view. Inspector rechecked 26 Dec without any request filter. **Fixed 26 Dec:** `ExaminationRegisterRoute` and `useExaminationGateModule` in src/routes/ExaminationDomainRoute.tsx now return `inspection_management` when a person holds `inspection_management.view` but not `prudential_supervision.view`, mirroring `can_read_examination`.
- GB-02 High: New annual plan cannot load ratings for anyone. Coral Harbour Bank's published rating is blank and AnnualPlanNew.tsx sorts it with localeCompare. Blocks T12-01, T12-04, T12-05 and the plan part of T10-07. **Fixed 26 Dec:** the `rated` query in the annual plan screen filters to records that actually carry a rating before sorting.
- GB-03 Medium: registration_officer sees "Queue unavailable" on the identity resolution queue (opened by address; not in their menu).
Not a defect: Entity Web Users failed only because of my read-only filter; it loads normally.

Facts to use
- Soufriere: LIC-2026-000175 active to 2027-12-22; renewal can be filed today; new expiry 2028-12-21.
- Soufriere accepted Q4 return: loans 8,550,000, NPL 352,000, ratio 4.1170%.
- Active NPL_RATIO threshold: warning 5, breach 10.
- c.baptiste: APP-2026-002071 submitted. qa-m04-primary: APP-2026-002072 submitted.
