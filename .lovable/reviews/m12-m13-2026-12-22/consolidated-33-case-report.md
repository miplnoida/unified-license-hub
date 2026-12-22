# OLRAS Modules 12 and 13 — consolidated 33-case report (2026-12-22)

Result recorded: Module 12 — 15 of 15 PASS. Module 13 — 18 of 18 PASS. Verified in the isolated draft with invented QA institutions and accounts. Not independently reviewed. Nothing was merged, published or emailed.

## Acceptance recommendation: ACCEPT, subject to the conditions below (updated 2026-12-22, 11:20 UTC)

**Isolated-draft results, not main-environment certification.** Module 12 — 15 of 15 PASS and Module 13 — 18 of 18 PASS were verified in this draft only, with its own data. Main-environment verification has not been performed. Nothing was accepted or published.

- Migration compatibility: the app's changes 0000–0225 are byte-identical to the saved copy of the app (78a3d5734); this draft's changes are 0226–0246 in order. Accepting the draft applies 0226–0246 to the app. The newest state of the app could not be re-downloaded from the draft; if the app has moved on, update the draft once more before accepting.
- Build clean. Automated tests: 35 of 35 server rule checks (`scripts/verify-m1213-examination-rules.sql`, rolled back after each run) and 18 of 18 focused tests in 4 files.
- Undo files exist for every draft change, including 0245 and 0246.
- The 33 journeys were not repeated. The update from the app cleared this draft's data, so the plans, examinations and thematic reviews named in the table below no longer exist in the draft; rechecks used placed test examinations (EXM-2026-00001 to -00003).
- No open security or functional blocker is known. Conditions: no independent review; main-environment verification after acceptance; the items under "Still open".

### Completed in the final acceptance checks (10:58–11:20 UTC)

| Item | Result |
|---|---|
| Reports released to institutions (DEF-E3-186, extended; change 0245) | Institution users read reports formally issued to their own institution for management response as well as issued final reports. On screen: the Meridian user sees both its reports, labelled; the Coral Harbour user only its own final report; the Windward user none. The unissued revision, an approved-but-unissued report, the recorded response, findings, corrective actions, workpapers and the examination record are not readable. |
| Read-only officer | No change. The existing Read Only role holds view rights for applications, institutions, licences, reports and returns only. It reads no examination, finding or corrective action, gets no examination figures on the overview and an empty findings report — consistent with its existing permissions. No permission was added. |
| Institution overview findings (DEF-E3-188, new, High; change 0246) | Found: an officer under another regulator was shown the institution's examination list and open-findings figure, and the figure counted confidential findings. Fixed. Lead examiner now sees "1 in progress · 1 open findings" on screen (confidential draft not counted); the responsible supervisor sees both findings; out-of-scope officers and the read-only officer see no examination figures. |
| Findings report | Responsible supervisor: the Meridian finding with its institution name. Read-only officer and market-conduct viewer: empty report. Officers without the report permission: refused. Preview mode only. |

### Completed in the merge-readiness run

| Item | Result |
|---|---|
| Final-report prerequisites on the server (DEF-E3-185) | Fixed (0243). Refused while a finding that is not closed — confidential and draft findings included — has no corrective action, or a workpaper awaits sign-off; accepted once met. |
| Stage change by an officer under another regulator (DEF-E3-187, new, High) | Found by the new test, fixed (0244). Only officers responsible for the institution can advance or cancel a prudential examination. |
| Issued reports for institutions (DEF-E3-186) | Fixed (0243). On screen each institution user sees only the issued final report of their own institution; draft-type report, unissued revision, management response, findings, workpapers and the examination record are not readable. |
| Information-request notice on the institution portal | Seen on screen in the bell and the Notification Centre of the Meridian user after the request was sent on screen; not shown to another institution. In-app only; no email sent. |
| Findings and corrective actions under the regulator limits | Responsible supervisor, lead examiner and reviewer read the finding and its action; the confidential draft finding only its author; officers under another regulator, the market-conduct viewer and the read-only officer read nothing and get a plain refusal page. |

## Cases

| Case | Status | Result |
|---|---|---|
| T12-01-A | PASS | Annual plan SP-2026-00001 (2027) built on screen from the published prudential ratings (Windward 4 - Marginal, Coral Harbour 3 - Fair, Meridian 2 - Satisfactory): risk-ordered activities, officers and planned days; approved by a second supervisor. DEF-E3-81 closed by retest. |
| T12-01-B | PASS | Incomplete plan, ineligible officer and approval by the preparer refused; officers outside the institutions' scope cannot read the plan; Approve plan is not shown to an analyst who cannot approve (rechecked on both plans). DEF-E3-83 closed by retest. |
| T12-01-C | PASS | Plan, activities and approval read back after reload and by the next role; examinations EXM-2026-00002 and -00003 were opened from plan activities and stay linked. |
| T12-02-A | PASS | Off-site review EXM-2026-00002 (Meridian), opened from the 2026 plan: the review shows the published rating 2 - Satisfactory and the eight accepted quarterly capital adequacy returns; scope approved by a second officer; information request RFI-001 sent, answered by the institution with a document and accepted; workpaper WP-001 on the 2025 returns signed off by a reviewer; finding SF-PRU-2026-00002 issued by the responsible officer; corrective action RA-2026-00002 raised; draft and final reports independently approved and issued; review closed with the follow-up action open. |
| T12-02-B | PASS | Refused: scope approval by its preparer; change to an approved scope; reviewer sign-off by the workpaper's preparer; report approval by its preparer; closing from the wrong step; moving on before the final report is issued; empty workpaper (button disabled). Officers under another regulator, a read-only officer and institution users cannot read the review information; another institution cannot see the request; a closed review refuses a new request and re-opening. |
| T12-02-C | PASS | After reload and as the next role (supervisor): overview, reports, finding and corrective action read back; history shows every step; finding and action are linked to the review and its workpaper; open corrective actions shows 1; the institution keeps its answered request. Officers outside the institution's responsibility read neither the finding nor the action (fixed in this run). |
| T12-03-A | PASS | Thematic review TR-2026-0002 across three banks: scope, evidence, three findings issued, three required actions, report prepared, approved by a second officer and published, follow-up verified, closure requested and approved by a second officer. Retest with a single-role prudential supervisor: TR-2026-0003 created and progressed to Findings Issued. |
| T12-03-B | PASS | Refused: empty title, no institution, finding without title, report approval by its preparer, closing without approved closure, finding or evidence on a closed review, adding an institution of another regulator. A market-conduct viewer under another regulator reads no review, finding, action, report or institution and cannot change anything. |
| T12-03-C | PASS | Review, findings, actions, report and closure read back after reload and by the second officer; notices recorded for creation, assignment, report publication and closure; out-of-scope page shows a plain 'not available' message. |
| T12-04-A | PASS | Plan changes (reassign, defer, amend scope) requested on SP-2026-00001 with reasons and decided by a second supervisor; the activity keeps its original due date and history. |
| T12-04-B | PASS | Change without a reason, to an ineligible officer, a second pending change and a decision by the requester are refused; out-of-scope officers cannot request or decide. |
| T12-04-C | PASS | Requested and decided changes, original and new dates and owners read back after reload and for the next role. |
| T12-05-A | PASS | Plan calendar lists every activity with owner, due date and overdue marking decided by the server; an activity is completed with a note and its follow-up stays visible. |
| T12-05-B | PASS | Completing without a note, by an officer outside scope and on a cancelled activity is refused. |
| T12-05-C | PASS | Calendar, overdue marking, completion note and linked examination read back after reload and for the next role. |
| T13-01-A | PASS | EXM-2026-00003 (Coral Harbour) opened from the plan with an eligible lead; scope prepared by the lead and approved by a different officer; the approved scope cannot be changed. DEF-E3-55, -64, -76 closed by retest. Evidence is this examination only. |
| T13-01-B | PASS | Passed earlier (2026-12-01); not repeated. |
| T13-01-C | PASS | Passed earlier (2026-12-01); not repeated. |
| T13-02-A | PASS | Team built with a reviewer and an examiner with a declared conflict; an out-of-scope examiner and a reviewer with a disqualifying conflict refused. The picker now offers only eligible staff (rechecked on EXM-2026-00002). DEF-E3-54, -64 closed by retest. |
| T13-02-B | PASS | Passed earlier (2026-12-01); not repeated. |
| T13-02-C | PASS | Team, roles, days and conflict declarations read back after reload and for the next role. |
| T13-03-A | PASS | Request RFI-001 sent; the institution user answered with documents; the officer opened them, recorded partial then full receipt. A notice to the institution is recorded when a request is sent (seen for EXM-2026-00002-RFI-001). DEF-E3-51 closed by retest. |
| T13-03-B | PASS | Short response, answer to an unsent request, answer by another institution, answer after acceptance and deletion of a sent request refused. |
| T13-03-C | PASS | Request, response, documents and receipt read back for both sides; officers outside scope and other institutions read neither the request nor the documents. |
| T13-04-A | PASS | Passed earlier (2026-12-01); not repeated. |
| T13-04-B | PASS | Passed earlier (2026-12-01); not repeated. |
| T13-04-C | PASS | Passed earlier (2026-12-01); not repeated. |
| T13-05-A | PASS | Passed earlier (2026-12-01); not repeated. |
| T13-05-B | PASS | Exit meeting without a date, with a future date or with too little detail refused; the draft report cannot start before the meeting is recorded. |
| T13-05-C | PASS | Exit meeting record read back after reload and by a second team member; outsiders can neither read nor change it. |
| T13-06-A | PASS | EXM-2026-00003 closed after the final report was independently approved and issued; follow-up RA-2026-00001 stays open. DEF-E3-60, -62, -69 closed by retest. |
| T13-06-B | PASS | Closure refused while a confidential draft finding, a missing follow-up action or an unsent information request remained; a closed examination refuses new requests, edits and re-opening. |
| T13-06-C | PASS | Closed examination, reports, finding and follow-up read back after reload and for the next role; overview now counts the open corrective action (1). |

## Problems found and fixed

- DEF-E3-170 (T10-02, Medium): Component rating selection was cleared before saving a prudential assessment.
- DEF-E3-171 (T13-03-A, High): Officers could not open the documents an institution attached to its response.
- DEF-E3-172 (T13-03-C, High): An officer outside the institution's scope could list an examination's information requests and other working records.
- DEF-E3-173 (T13-06, High): A confidential finding could not be issued by anyone; no responsible officer could be named.
- DEF-E3-174 (T13-06-B, High): A closed examination still accepted a new information request.
- DEF-E3-175 (T13-02-A, Medium): The team picker offered institution users and out-of-scope staff (server refused them).
- DEF-E3-176 (T12-03-B, High): A thematic report could be approved by the person who prepared it.
- DEF-E3-177 (T12-03-B, High): A thematic review could be closed by a direct status change, skipping closure approval.
- DEF-E3-178 (T12-03-B, High): A closed thematic review still accepted a new finding.
- DEF-E3-179 (T12-03-C, High): Thematic reviews could be read by any market-conduct viewer and changed outside the officer's regulator scope.
- DEF-E3-180 (T12-03-A, Medium): A prudential supervisor could start but not progress a thematic review: the screen asked for a permission the server does not require.
- DEF-E3-181 (T13-06-C, Low): Examination overview showed 0 open corrective actions when the action belonged to a finding the viewer could not open.
- DEF-E3-182 (T12-02-A, Medium): The off-site review did not show the institution's returns or published rating.
- DEF-E3-183 (T12-02-C, High): A prudential finding and its corrective action could be read by officers not responsible for the institution, including under another regulator.
- DEF-E3-184 (T12-01-B, Low): Approve plan was shown to officers who cannot approve (server refused).

## Still open

- No independent review. Main-environment verification not performed.
- AML/CFT findings could not be opened (no AML/CFT records in this draft; AML/CFT rules were not changed).
- Other parts of the institution overview (prudential, enforcement and other sections) are decided by permission only, not by responsibility for the institution; not examined in this run.
- Findings report checked in preview mode, not as an exported file.
- Thematic reviews cannot be reopened after closure (by instruction).
- Off-site review toast says 'Moved to Fieldwork' (wording only).
- Test data in the draft: EXM-2026-00001 to -00003, SF-PRU-2026-90001/90002, RA-2026-90001, EXM-2026-00002-F01 (placed directly), 15 m1213 accounts.
