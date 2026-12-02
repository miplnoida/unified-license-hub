# Execution record - 2 Dec 2026 round 4

## Sessions
- 12:55 UTC automatic sign-in resolves to the account signed in to the preview: a genuine account. Not used; session file removed.
- 12:56 UTC named sign-in as qa-e4-admin@qa.olras.invalid: refused ("Only workspace admins and owners can mint a session as a specific auth user"). Not retried.

## T03-01-B New institution registration, negative (EV-E4-19) - Partial
Before and after (read-only): registrations 11, accounts 82, queued notices 4,568; no code issued or captured for the probe address.

On screen, signed out (`ev-e4-19/`):
- B1 empty step 1 -> stays on step 1; "Sector / Sub-sector / Category is required"; notice "Please select sector, sub-sector and category to continue."
- B3 later steps cannot be opened from the step bar.
- B4/B7 no registration request left the page.
- B5 /registration/portal, /admin/registration-review, /admin/registration-review/<id>, /registration-status, /update-registration-form -> sign-in page with the return address.

Refusal requests, signed out:
| # | Attempt | Answer |
|---|---|---|
| D1 | empty body | Missing required fields (8 named) |
| D2 | non-JSON body | refused; raw parser text (DEF-E4-27) |
| D3 | no password or names | Missing required fields: password, first_name, last_name |
| D4 | terms not accepted | You must accept the Terms & Conditions |
| D5 | email never verified | Email verification is required before registration |
| D6 | email already registered | This email is already registered (PRIMARY_USER_EMAIL_EXISTS) |
| D7 | wrong method | refused; raw parser text (DEF-E4-27) |
| D8 | verify a code never issued | No valid verification code found |
| D9 | verify without email | 400 Email and code are required |
| D10 | request code without email | 400 Email is required |
| D11 | approve a registration | 401 Unauthorized |
| D12-14 | read / insert / change registrations | 401 permission denied |

Not covered (needs QA staff sessions): signed-in non-officer, wrong-regulator officer, action in the wrong state, audit of those refusals.

## Screen fixes (not yet retested in the browser)
- DEF-E3-81: `src/components/entity-detail/SupervisoryPlanTab.tsx`, `src/lib/supervisoryPlanRefusal.ts`, test `src/test/supervisoryPlanTabCreate.test.tsx` (3).
- Plan record (`/supervision/plans/:id`, RC-09 remainder): submit, approve, return, start, complete, cancel through the governed decision operation, plus history; `src/pages/supervision/SupervisoryPlanRecord.tsx`, `src/lib/supervisoryPlanDecisions.ts`, test `src/test/supervisoryPlanDecisions.test.ts` (6). Server refuses approval by the preparer or submitter.
- DEF-E3-80: `src/components/entity-detail/WebUsersTab.tsx`, `src/lib/webUserCreateFailure.ts`, test `src/test/webUserCreateFailure.test.ts` (4).

## Totals
77 PASS / 34 Partial / 8 Blocked / 226 Not tested / 24 Frozen = 369.
