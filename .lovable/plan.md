# Execution with the QA Security Administrator session

Confirmed now: the preview session is `qa-e4-admin@qa.olras.invalid` and it works. The conversation is in plan mode, where cases cannot be run; approving this starts execution at step 1.

Baseline: 77 PASS / 34 Partial / 8 Blocked / 226 Not tested / 24 Frozen. Target today 130, reported against what is actually verified.

## What this account can reach (read from its role today)

Security Administrator, no regulator, not a Super Administrator. Permissions: roles and permissions (view, create, edit, delete, assign role, assign permissions, catalogue, coverage), users (view, create, edit), activity log (view, export), security events (view), settings (view), AI panels (view).

It has no licensing, registration, prudential, conduct, examination, fee, form, workflow or master-data permission, and standing rules forbid changing QA roles. So most of the queue, including the Supervisory Plan retest, cannot pass on this account; each such case is recorded with the role it needs and skipped.

## Execution order

1. Partial cases reachable now: T02-05-C (role and scope persistence), T19-04-A / B / C (activity log, with retests of DEF-E4-15, DEF-E4-16 and DEF-E4-19), T02-06-B and T02-06-C (session, lockout, wrong-state recovery, refusal audit), T18-06-A where export of the activity log applies.
2. Whole features this account owns, all three cases each: staff roles and permissions (create a QA-named role, edit, permission assignment, refusal of protected roles, coverage view), users (create, edit, deactivate a QA-named staff record only through the screens; no real email - QA addresses are withheld), settings read access, security events, AI panels read access.
3. Refusal criteria of other cases that this account can prove: direct opening of licensing, prudential, conduct, fee, form, workflow and master-data screens and actions must be refused with a clear notice. These complete the "unauthorized actor" criterion only; a case passes only when all its criteria are met.
4. Retests reachable now: DEF-E3-80 (Create Primary/Secondary User button and plain refusal on a QA-B1 institution; no Primary User is created while the hold is active), DEF-E4-14, DEF-E4-15, DEF-E4-16, DEF-E4-19, DEF-E4-20.
5. Journey "platform access administration" (role -> permissions -> user -> sign-in effect -> activity log) reported with routes, QA record references, screenshots and a short demonstration sequence.
6. Confirmed screen defects are fixed and retested in the same round; database or backend needs go into one consolidated request.
7. Workbook, tracker, queue statuses and evidence updated after every 10-15 executed cases; closing report with executed cases, new passes, completed features and journeys, screenshots, totals, and the role each skipped case needs.

## Owner actions that unlock the rest (unchanged)

- Sign in to the preview as each other QA account in turn before a message (officer, supervisor, analyst, approver), after their passwords are reset in `/admin/users`.
- Give those accounts QA-B1 responsibilities (`.lovable/reviews/e4-b2/scope-transition-checklist.md`, section C); Conduct Analyst and Conduct Supervisor on QA-B1 only.
- Supervisory Plan creation and approval need two QA users with prudential permissions; administration and configuration cases (sectors, licence types, forms, workflows, fees) need a QA user with those configuration permissions, or your explicit approval to add them to a QA role.

## Unchanged restrictions

Primary User hold active; no genuine records or accounts; no new QA sign-in accounts beyond QA-named records created through the screens for user-management cases; no real emails, payments, publishing or scheduler runs; frozen cases untouched; no QA role changes without approval.

## Technical details

- Session: preview-user identity, renewed each turn; every case is driven in the browser, with read-only queries for persistence checks.
- Evidence under `.lovable/reviews/e4-b2/results/`, evidence IDs continue from EV-E4-20.
