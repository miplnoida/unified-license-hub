## Technical details

**Schema, forward-only from `0324`**

- `staff_portfolios.coverage_mode` (`all` | `listed`), backfilled from existing scope rows.
- `staff_portfolio_scopes`: nullable `effective_from`, `effective_to`, `notes`, inheriting the portfolio's.
- No unique index, because existing duplicates cannot be ruled out. A trigger and per-user lock refuse new ones.

**Responsibility routines**

- New atomic `staff_sector_responsibilities_change` with an expected-version check, scope guard and audit.
- `staff_responsibilities_batch_save` stays the whole replacement, with the lock and a fix for institution scopes, which its validator currently rejects.
- Scope add, remove, end and upsert gain the lock and the `sec_staff_portfolio_guard` rule.
- `staff_portfolio_allows`, `work_allocation_can_take`, `complaint_read_within_portfolio`, `sec_user_regulators` and `notification_regulator_permission_holders` share one "in force" definition.

**Ended rule**

- `staff_function_access_ended(user, function)`: at least one ended or expired responsibility for that function (or function-neutral), and none in force. A future one does not lift it.
- `has_permission` and `sec_has_permission` are not changed.
- Enforced first in `staff_portfolio_allows`, which `regulatory_scope_allows` and `regulatory_assignment_scope_allows` already call. That covers conduct, examination, returns and supervisory-monitoring callers.
- Complaints use `complaint_read_within_portfolio`, and Fit & Proper uses `fp_staff_covers` and `fp_regulator_visible`. Licensing uses the application helper below.
- For registration, enforcement and other paths outside those checks, only the function's own routines are extended, with a restrictive read rule where the dependency check proves it is needed.
- The AML/CFT function keeps its current branch, compared before and after for every responsibility state.

**Application limit**

- `application_within_responsibility(user, application)`: sector from the application, then the linked licence, then the institution, as the application list already does.
- Applied in `can_read_application`, `can_mutate_application`, `application_read_all`, workflow actions, `application_triage_update`, and restrictive read rules on linked tables (up to about 30) that staff can read.
- About 75 owner-rights routines and 18 server functions are inventoried. Each is gated or recorded as not exposing application data to staff.

**Impact check:** one standalone read-only SQL file that works on the app's current structure, with execution steps, tested here on a populated copy.

**Checks:** access matrix (role × responsibility state × function), migration replay on a populated pre-change copy, rollback run and verified, build, typecheck, affected tests, and the app's latest migration journal.
