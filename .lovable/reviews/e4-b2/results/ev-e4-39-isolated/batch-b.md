# EV-E4-39 isolated run - Batch B (administration, configuration, roles) - partial

Environment: draft "QA Certification EV-E4-39", its own test database. 9 Dec 2026, 09:55-10:25 UTC. Browser: Python Playwright, headless Chromium, 1280x1800. No email left the system (dispatch log: email skipped only, 0 sent). Scripts `scripts/b1.py`-`b4.py`, `c1.py`-`c10.py`; screenshots `screenshots/b2_*`, `b4_*`, `c*`.

Batch B is NOT complete: 2 of 41 cases were run to a result. The rest are listed at the end.

## Priority items

| Item | Result |
|---|---|
| Save Roles on Employee Management (D-ISO-02) | Cause confirmed: the role-saving routine compares a role level with text. Exact change and rollback prepared (`proposed-changes/P1`). Not applied - database change needs approval. |
| "Verify payments" cannot be ticked (D-ISO-03) | Cause confirmed: the role screen's catalogue has only View / Create / Edit for fees; the server checks a fourth action. Change and rollback prepared (`P2`). Not applied. |
| Finance officer sees no payments (D-ISO-09) | Read rule prepared with rollback (`P3`). Security change - not applied. |
| Fee / fit-and-proper declaration has no screen (D-ISO-08) | Signed-in users hold no privileges on that table, so a screen cannot work without a database change. Change and rollback prepared (`P4`). Not applied. |
| No regulator chooser (D-ISO-01) | The chooser exists in the code but is shown nowhere; project rule says the active regulator is only a preference. Owner decision needed (see `proposed-changes/README.md`). |

## Cases run

### T01-01-B Sectors, sub-sectors, categories and regulators - negative: Not tested -> PASS (isolated draft, own test database)

Criteria: invalid operation blocked server-side; no unauthorised mutation; actionable error and audit where required.

- Browser, Super Administrator (`b2.py`): duplicate regulator name and duplicate code -> "A regulator record with these details already exists" (server 409); duplicate sector / sub-sector / category, also in other letter case -> "Duplicate Entry - A sector with this name already exists"; empty name refused. Dialog stays open. Counts before and after 7 / 27 / 46 / 19: unchanged.
- Server rules present: unique name per level and unique regulator code.
- Wrong actor (`b1.py`, `b3.py`): direct change, delete and insert on regulators, sectors, sub-sectors, categories, services refused for signed-out (401), applicant, reviewer, approver and Finance (403); the save command refuses them with "not_authorised: sectors requires settings.edit". Tables unchanged.
- Audit: creations and the earlier sector change are in the configuration change history (regulators, sectors, sub-sectors, categories: CREATE; sectors: UPDATE).

### T01-06-B Fee and calendar configuration - negative: Not tested -> Partial (isolated draft)

- Fee screen (`b4.py`): no category -> "Category is required"; no name -> "Name and at least one fee type are required"; negative or empty amount -> "Amount required and > 0"; same category and fee type again -> "A fee already exists for this category and fee type". Fees before and after: 149.
- Wrong actor: direct writes to fee settings, fee types and currencies refused (401 / 403).
- Not met: the duplicate-fee and name rules are enforced by the screen only; the server has no matching rule (only "amount not negative"). D-ISO-17.
- Not run: calendar and holiday refusals.

## Fixtures created through the screens (for later batches)

- Institution Primary User for Castries Cooperative Credit Union Ltd, created on Licensee Web Users with a staff-entered temporary password; first sign-in forced a password change; then reached the dashboard with My Institution, My Returns and Post-Licensing in the menu. The account is recorded as a QA identity; no email was sent.
- Service "Change of Registered Office" (Master Configuration > Services) and a published post-licence form "Change of Registered Office Notice" tied to it.
- Direct statement (no screen exists): `setup/setup-postlicence-service-stage.sql` marks the QA service as post-licence.

## Post-licence review declaration - not verified, blocked by defects

The declaration fix is applied to the post-licence page and covered by the rule tests, but no post-licence request could be created in the browser:

1. D-ISO-13 (high). A service created on the admin screen has no lifecycle stage and no screen sets one. The request page offers it ("1 form(s) found"), the server refuses: "The selected service is not a post-licence or renewal service."
2. D-ISO-14 (medium). That refusal shows nothing to the user: Proceed to Application does nothing.
3. D-ISO-15 (high). After the stage was set directly, the server refuses: "The selected licence does not belong to the selected entity." The licence issued in Batch 1 is held under the applicant's id (`licenses.holder_id`), while the institution record created at issue has a different id, and the Primary User belongs to the institution record. A Primary User provisioned for the institution therefore cannot file any post-licence request. The exact change is not prepared: it depends on a decision about which id is the institution's identity at licence issue (issue the licence to the institution record, or let the request check accept the institution linked to the licence).

## Other defects and observations found

- D-ISO-16 (low). Publishing a form logs a background refusal "Fields of a published form version cannot be changed" (the form is published correctly).
- D-ISO-17 (medium). Duplicate fee for the same category and fee type is refused only by the screen.
- D-ISO-18 (medium, known gotcha). Licensee Web Users lists the applicant accounts as "Primary" of their institution; the server still accepted a real Primary User for the same institution because the applicant holds no Primary membership. Screen label and server rule disagree.
- Refused receipt changes are not written to the audit trail (issuance is).

## J04 Pre-licensing and new licence - stays Partial. Remaining criteria

| Required | State |
|---|---|
| Service discovery and draft | Run (Batch 1) |
| Application submission | Run (Batch 1) |
| Scrutiny and correction (RFI, answer, continue) | Run (Batch 1); two background errors open (D-ISO-06, D-ISO-07) |
| Assessment and recommendation | Run, but needed two direct database statements (T04-04-C Partial) |
| Decision and issuance | Run (Batch 1) |
| Negative disposition: rejection | Attempted, not completed. Applicant B submitted APP-2026-000002 (one submit call on double-click, status Submitted, one workflow case); the reviewer forwarded it; at Final Decision the approver is offered Approve only. The QA approval workflow was published in Batch 0 with Approve as the only step action, and a running case keeps its published version. Needs a new workflow version that allows Reject and a new application. APP-2026-000002 stays at Final Decision, blocked by "Fees - No verified application payment exists" (gate shown again). |
| Negative disposition: withdrawal by the applicant | Not run |
| Licence application AI (advisory) | Not run |
| Link 03 Registration and Entity 360 | Institution record created at issue; id mismatch with the licence holder (D-ISO-15) |
| Link 05 Post-licence services | Blocked (D-ISO-13, D-ISO-15) |
| Link 06 Fit and proper | Not run (declared not applicable for this licence type by a direct statement) |
| Link 08 Fees and payments | Run: EC$ 750.00 (XCD), invoice INV-2026-000001, receipt RCT-2026-000001 |
| Link 09 Returns | Not run (no return obligation configured) |
| Link 17 Reports | Not run |
| Compare source, portal, task and report state | Source and portal compared; task and report not compared |

## Not run in Batch B

T01-02-A/B/C, T01-03-B, T01-04-A/B/C, T01-05-A/B/C, T01-06-A/C, T19-01-B/C, T19-03-A/C, T19-05-A/B/C and the eleven B/C identity cases: not reached in this session.
Needs a shared or production-like environment (cannot be shown in an isolated draft): T19-06-A/B/C backup and recovery, T19-07-A/B/C load targets, T19-08-A/B/C migration and cutover.

Next runnable case: T01-03-B (form studio refusals), then T01-05-B, T19-03-A.
