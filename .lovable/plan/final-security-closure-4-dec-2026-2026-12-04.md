# Final security closure (4 Dec 2026)

Already under way: a fresh deep scan was started against the saved changes, and the full regression run from the last round is still running. Both results go into the final report.

## Owner conditions (4 Dec, 13:56 IST)
- The consolidated QA checklist is delivered first, so manual verification runs alongside development.
- E: assignment sheet only; no regulator is assigned automatically.
- P11: existing complainants keep a working way to track throughout the transition.
- S7: the existing profile read rule is not removed until all 58 readers are switched and name display is verified.
- Registration, password setup and downloads: end-to-end regression of the existing journeys before each is called done.
- Second sign-in enforcement is verified on a controlled QA account before security closure is claimed; until then it is reported as not closed.
- Every Critical, High and Warning finding is reconciled against current code and database; none is suppressed.

## Work, in build order

Groups 1 to 5 are independent and run in parallel; group 6 closes.

### 1. E - strict regulator scope (approved, not deployed)
- Produce the affected-staff list from live data: each non-Super-Administrator staff account without a regulator, their role, the institutions and licences they act on today, and the regulator(s) each would need.
- Deliver it as one sheet for you to assign from. No regulator is assigned automatically and the prepared scope change stays unapplied until the list is resolved.

### 2. P11 - complaint tracking by access code
- Signed-out tracking accepts the access code only; reference plus email no longer opens a complaint.
- Transition for complaints without a code (18 of 27 when last read): the tracking page offers "send me an access code", which issues a code to the address already on file and answers identically whether or not the reference exists. Signed-in complainants keep tracking as today.
- Codes are stored hashed, expire, can be revoked, and attempts are counted and limited.
- Tested only on QA complaints, whose notices stay held; no email leaves.

### 3. P12 - AML/CFT examination read restriction (security only)
- Apply the prepared rule: examinations and findings are readable only with the view permission of the record's supervision domain (prudential: prudential or inspection view; AML/CFT: AML view; conduct: market-conduct view; no domain: prudential). Institution users still see an issued report.
- Page gates are aligned with the same rule. No AML/CFT record, policy or workflow changes; the functional freeze stays.

### 4. S7 - record-scoped profile look-ups
- Add a small set of shared look-ups that return only the display fields a screen needs, each checked against the record or assignment context (name for a record, eligible assignees for a picker, members of an institution the caller covers).
- Switch all 58 readers to them through one shared helper, grouped by pattern, with name display kept on every screen.
- Narrow the profile read rule (own profile, Super Administrator) only after every reader is switched and the automated checks show no remaining direct reads.

### 5. Remaining hardening
- Registration codes: bind the code to the requesting session, single use, and one uniform answer whether or not an address is known.
- Credential delivery: one-time, expiring set-password link in place of an emailed temporary password; forced password change kept; QA identities still receive nothing by email.
- File downloads: served through the permission-checked function with short-lived, revocable grants, replacing direct five-minute links, module by module.
- Configuration: prudential thresholds readable by staff and by the return validation path only; workflow notice wording limited to approved templates unless the editor holds the template permission.

### 6. Verification and close
- W-DYN routines and the notification-recipient Critical: rolled-back authorization tests on QA records (allowed caller, refused caller, out-of-scope record), nothing sent.
- Full regression, typecheck, build, lint baseline.
- Second deep scan after the last change; reconcile every Critical and High.
- One consolidated signed-in checklist for the QA analyst (account, steps, expected result, case IDs), replacing the earlier lists.
- Tracker, roadmap, evidence and a final GO/NO-GO report.

## What cannot be proven by me
Signed-in browser checks (no QA session is open to me), GitHub CI results, and any step that would need a real email. These are listed in the checklist rather than marked passed.

## Technical details
- E: read-only queries over staff roles, regulator assignments and recent actions; output in `.lovable/reviews/e4-b2/`.
- P11: replace `get_public_complaint_tracking_v2` with the prepared code-only version; new request-code routine and function with rate limits, writing to `complaint_tracking_credentials`; public tracking page updated.
- P12: `can_read_examination_in_domain` plus `examinations_read` / `exam_findings_read`; `useExaminationGateModule` mirrored.
- S7: security-definer look-ups with fixed search path and restricted execution; a shared `profileLookup` helper and hook; the 11 views keep their restrictions; service-rights readers reviewed; final migration drops the broad staff read rule.
- Hardening: `send-registration-otp` / `verify-registration-otp`, `create-web-user` and `complete-password-change`, a download function with a grants table, and read rules on threshold tables.
- Each database change is its own migration with in-change rolled-back tests and a saved rollback that never restores wider access.
- Untouched: existing business records, Apex memberships, Primary User containment, regulator assignments, bulk intake (disabled), second sign-in check (enabled for no one).
