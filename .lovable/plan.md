# Execution order (your seven items, as instructed)

## Confirmed just now (read-only)

- The four live routines match the intended implementation exactly (fingerprints of the live bodies equal those of the reviewed file and of migration 0046).
- The new permission exists and is held by 0 roles. The shared replacement routine cannot be called by signed-in or signed-out users.
- No Primary User replacement has run since the change was applied; no ended Primary link exists anywhere.
- One portal-access request of type "Primary User change" is waiting (status Submitted). Approving it would run a replacement.
- Risk: an ended Primary link can still file returns through the unresolved S16 paths (measured earlier). The previous routine ended links the same way, so this exposure existed before today's change; it is not new, but it is still open.
- Open point: the shared routine is also executable by the certification-runner database role through default grants. I will check whether that is intended and include it in the stabilization.

## 1. Stabilize

- Write the executable rollback (three routines restored to their previous live text, shared routine dropped, permission removed) and verify it in a cancelled transaction by comparing fingerprints with the definitions that were live before 0046.
- Record the deployment deviation in the defect register.
- Containment until S16 is applied: no replacements. Nobody but the two Super Administrators can run the direct route; the waiting "Primary User change" request must not be decided. If you want a hard stop instead of an instruction, I will present the verified rollback for approval rather than run it.

## 2. Frontend

- Hide Assign/Change Primary User without the dedicated permission; Super Administrators keep it.
- Add the permission to the app's permission catalogue so it appears in Role Management; verify screen and database use the same permission. No role is granted it.

## 3. S16

- Finish the eight routines, seven read rules and the licence-certificate storage rule; complaint-attachment test with valid synthetic records.
- Active, ended, revoked, expired and future-dated cases across both access stores; officer and Super Administrator checks; two-session Primary User replacement test.
- Apply S16 only if every previously approved safety condition passes; otherwise report what failed.

## 4. Regression

- Full suite, typecheck, build, lint and the existing CI checks, unchanged.

## 5. Functional work in parallel

- Build the 268-case execution queue from the original workbook.
- Correspondence delivery-wording and declaration defects; other known defects inside the approved boundary.
- S7 package prepared, not applied.
- Functional testing resumes with the 33 Partial cases the moment a QA sign-in works.

## 6. Records

- Tracker, workbook, defect register, migration and rollback files, evidence. No publishing.

## Technical details

- Rollback file: `.lovable/reviews/e4-b2/sql/v6/def-e4-21-primary-user-replacement.rollback.sql`.
- Live body fingerprints: guard `ee9fc0ef…`, shared routine `980bbbd1…`, `assign_primary_user` `d345fa4b…`, `entity_access_request_decide` `5fc67a42…`.
- Screen: `PrimaryUserCard.tsx` behind `PermissionGate` on `license_management.assign_primary_user`; `src/lib/rbac/catalog.json` gains the entry.
- S16 SQL: `sql/v5/s16-institution-access-integrity.sql` and `s16b-certificate-storage.sql`.
