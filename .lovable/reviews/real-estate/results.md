# Real Estate under an explicitly chosen regulator - results (26 Dec 2026)

Change 0407 plus the edit form. No sector, application, licence, workflow, fee, form, role or existing responsibility changed.

- Server test `supabase/tests/regulatory/real_estate_explicit_regulator.sql`: 81 checks pass (rolled back). Covers all save routines called directly.
- All 20 tests in `supabase/tests/regulatory` pass with Real Estate set up as in the app (no regulator).
- On screen: administrator steps for both officers, officer review, final approval; 31 + 3 checks. Two early comparisons failed only on list order in the check itself and passed when compared as sets. The first final approval was correctly stopped by the fee and sufficiency gates until the example payment and check existed.
- Full app suite: 3,652 of 3,669 pass; the 17 failures are listed below and are the recorded ones.
- Live app, read-only: no existing entry breaks the new rule; 331 app changes are an unchanged prefix of the draft's 408.
- Undo rehearsed (rollback.sql).

- Independent review: no bypass, no change to application or licence access, undo text identical to the previous rules. One issue found and fixed: the "Specific work" form chose Saint Lucia for other regulators' sectors because of its whole-regulator duties, which the server now refuses; the form now uses the sector's own regulator. 2 more screen tests, 4 on-screen checks, administrator steps repeated on the final version.
- Known, harmless: the several-areas routine's trial mode (not used by any screen) does not run the placement check; the real save does.
- After that fix only the related app tests were repeated (57; one failure, already in the list below).

## 17 recorded failures
- src/test/amlAssessmentReview.test.tsx > AML-07 review, decision and publication surface > UI-REV-09: raises a structured challenge through the governed operation
- src/test/amlSupervisoryActivityContract.test.tsx > OSUI-13 — one object, many views > OSUI-13 has no offsite-specific workspace, page, route or panel
- src/test/config/sectorMasterData.test.tsx > Master taxonomy independent of regulator > reads all three master lists without regulator filter but preserves Services scope
- src/test/csvSafe.test.ts > every screen that downloads a spreadsheet file uses the formula-safe writer > finds no export that writes record text unprotected
- src/test/passwordUpdateValidation.test.tsx > other password-update entry points > rejects matching spaces on profile before sending any password
- src/test/passwordUpdateValidation.test.tsx > other password-update entry points > shows all three blank fields in Profile and blocks reauthentication and update
- src/test/rbac/actionCoverage.test.ts > RBAC action coverage > Submit category holds at 100% (Slice 21 floor)
- src/test/rbac/actionCoverage.test.ts > RBAC action coverage > destructive/export categories keep 100% coverage (Slice 19 floor)
- src/test/rbac/actionCoverage.test.ts > RBAC action coverage > no destructive/mutating action buttons are unguarded (Slice 17 floor)
- src/test/rbac/actionCoverage.test.ts > RBAC action coverage > overall coverage is 100% (Slice 22 hard floor)
- src/test/rbac/actionCoverage.test.ts > RBAC action coverage > overall coverage stays at or above the Slice 22 baseline
- src/test/rbac/catalogueIntegrity.test.ts > permission catalogue integrity (GAP-F0-02) > every orphaned catalogue entry is dispositioned
- src/test/rbac/catalogueIntegrity.test.ts > permission catalogue integrity (GAP-F0-02) > every referenced permission exists in the catalogue
- src/test/rbac/catalogueIntegrity.test.ts > permission catalogue integrity (GAP-F0-02) > the disposition register carries no stale rows
- src/test/registrationSupportingDocuments.test.tsx > registration verification and document guidance > uses the selected document type rules in every message and the file picker
- src/test/routeCoverage.test.ts > Route coverage — ModuleRoute guards agree with ROUTE_MODULE_MAP > every guarded route resolves to the SAME module via getModuleForPath
- src/test/secCrit01bRegistrationBinding.test.ts > SEC-CRIT-01B registration-bound upload capability > server function requires journey, durable file record and registration match
