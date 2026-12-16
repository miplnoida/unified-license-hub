# Current Step removed for administrators

Date: 2026-12-16

## Requested outcome

Current Step must not be shown to administrators either. Administrator review capability must remain available.

## Changes

- Application Detail labels the internal workflow workspace **Review** instead of **Current Step**.
- The Current Step summary card is no longer rendered.
- The Details snapshot no longer reads or displays a Current Step field.
- External users still cannot open the internal review workspace through a direct link.
- Applicant Preview behaviour is unchanged.

## Verification

- `bun run test -- src/test/applicationViewMode.test.ts src/test/applicationDetailAudience.test.tsx src/test/applicationReviewAnswers.test.tsx --maxWorkers=2`: 3 files, 22 tests passed.
- Platform build entry `2026-12-16T11:37:55Z`: build OK.
- Chromium at 1280x1800, with intercepted service responses and no business-record writes:
  - Simulated pre-licence applicant: direct workflow link opened Details; Current Step absent; saved-answer Preview opened and closed without declaration or submission controls.
  - Simulated post-licence primary user: same applicant checks passed.
  - Simulated internal analyst: Review was present and active for the direct workflow link; Current Step tab and Details field were absent.
- Reviewed `staff-review.png`, `staff-details.png`, and `pre_licensee-details.png` from `/tmp/browser/application-current-step-all-audiences/`.
- `git diff --check`: clean.

No database, permission, workflow, or published-application change was made. The genuine user account was not used; live-account appearance remains for the user to confirm after refreshing Preview.
