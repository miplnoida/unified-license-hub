# Fix 8 of 12 — Prudential assessments and risk of record

Migrations `0107_prudential_assessments_risk_of_record`, `0108_prudential_risk_of_record_read_models` and `0109_prudential_assessment_actor_role_fix` (applied in this draft only). Rollback `rollback-0107.sql` (covers all three), earlier routine bodies in `before-0107/`. Existing assessments are not changed. Rows written on acceptance: one risk-of-record entry per institution that has an approved or closed assessment.

## What was found

| Item | Found |
|---|---|
| PRU-05 | No prudential risk of record. The state panel, overview, institutions list and sector figure showed the newest assessment's rating in any status, drafts included. The sector figure compared the whole rating text with "4"/"5", so "4 - Marginal" was never counted. |
| PRU-06 | Create, save-draft and component-save stored the suggestion and signal snapshot sent by the browser. |
| PRU-07 | Any filing and any version could be linked; nothing checked the institution or the accepted version. |
| PRU-08 | Only "creator cannot approve". The creator could review, approval could skip review, the reviewer could approve, component ratings stayed editable after submission. |
| PRU-10 | The workspace treated Submitted as editable. In the PFMI screens the operator's self-rating alone counted as rated. |

## What changed

- **Risk of record** `prudential_risk_of_record`: numbered per institution, one current entry, written only by approval (`prudential_risk_of_record_publish`, service role only), unchangeable afterwards (only the current/superseded markers move). Latest period end stays current; the same period approved again is a re-assessment and the later approval wins; an older period approved later is kept as history.
- **Evidence** stored in the entry: the filing and accepted version, or "no filing relied on: <reason>"; the signal snapshot frozen at submission; "changed since submission: ..." when metric values or current breaches differ at approval; component ratings, rationale, conclusion; reviewer and approver.
- **Starting entries**: per institution, the approved or closed assessment with the latest period end, then the latest approval (`source = backfill`).
- **Readers**: staff only (`prudential_risk_of_record_can_read`: Super Administrator, or internal staff with view-all or an assignment to the institution). An institution link or membership never qualifies. The state panel, overview, institutions list, sector figure and profile read the rating from the current entry only.
- **Nothing from the browser**: no suggestion is stored; the snapshot is built by the server from the bound filing (`prudential_assessment_signal_snapshot_build`); the bound version is chosen by the server.
- **Filing rule**: the filing must belong to the institution (create, save, submit); approval needs its accepted version, or the author's "No filing relied on" mark with a reason of at least 10 characters. A filing and the mark cannot both be set.
- **Separation**: reviewer and returner must not be an author; approval only from Reviewed, by someone who is neither an author nor the reviewer. Author = creator, anyone in `prudential_assessment_contributors` (recorded from now on), anyone who created or updated a component rating, anyone in the audit trail for create / draft save / component save. No Super Administrator exemption.
- **Freeze**: draft content, the no-filing reason and component ratings cannot change from submission until the assessment is returned.
- **Screens**: workspace read-only unless Draft or Returned; stage buttons are `GuardedButton` on the server's permission and show the server's reason when the person may not act; "No filing relied on" card on the Evidence tab (`GuardedButton`, `record_camels_assessment`); published-entry banner; "Risk of record history" on the institution profile; PFMI counts only the regulator's rating.
- **0109 (found in verification)**: the reader that tells the screen "you prepared / you reviewed this" answered "no" for officers whose access comes from an "all institutions" scope, so the disabled reason would not have shown for them (the server still refused). It now answers for the signed-in person in every case.

## Verification

**Run — server, one rolled-back transaction** (`verify-fix08.sql` Section 1, output `verify-fix08-output-2026-12-11.txt`, 52 lines, no "NOT REFUSED"):
- A1–A4 browser suggestion, snapshot and foreign version ignored on create, save and component save; snapshot built from the bound filing.
- B1–B3 another institution's filing refused on create and save; mark refused while a filing is linked.
- C1–C11 submit freezes; component ratings refused by routine and by table write; author cannot review or return; approval from Submitted refused; reviewer and author cannot approve; what the screen is told.
- D1–D18 publication, evidence incl. the "changed since submission" note with the submitted snapshot kept, entry unchangeable, audit row, a newer draft rated 5 does not show, no-filing rules (short reason, approval refused, Return at Decision, mark after return, frozen after submission), later period becomes current, older period is history only, same period re-assessed becomes current, exactly one current, history fields.
- E1–E6 officers recorded as saving the draft or a component are authors; Super Administrator who reviewed cannot approve; unaccepted filing allowed in draft, refused at approval.
- F1–F3 read rule: institution user holding the prudential view permission and a current link is refused; My Institution data carries no rating.
- G1–G3 starting-entry statement takes the later period although it was approved earlier; list and sector figure read the entry ("4 - Marginal" now counted).
- H1–H3 grants.

**Run — browser, three separate signed-in people** (`browser-fix08-author-reviewer-approver-2026-12-11.txt`): author records "No filing relied on", saves rating and rationale, submits; sees everything locked and Review/Return disabled with "You prepared this assessment…". Second officer sees it locked, records a rationale, marks reviewed; sees Approve disabled with "You reviewed this assessment…". Third person sees the institution page at "Not rated" before approval, approves; banner "Published as risk of record v1"; the institution page shows "2 - Satisfactory · Risk of record v1"; history row with period, approval time, approver and the no-filing reason.

**Run — access tests through the data API** (`browser-fix08-access-tests-2026-12-11.txt`): institution user gets no rows, a refusal for the history, null for the current entry, no rating in the state or My Institution data; direct insert/update/delete of an entry, the internal routines, the contributors list and a direct change of an approved assessment are refused for a signed-in Super Administrator.

**Not run**
- `rollback-0107.sql` (written from the saved bodies; the draft's query role cannot replace routines).
- The migration's own starting-entry step on real data: this draft had no approved assessment, so it wrote nothing here. G1 runs the same statement on rows created in the transaction. Run Section 0a against the app to see the entries acceptance will create.
- A linked-filing approval through the browser (server-checked in A/D; the browser journey used the no-filing route). The "New assessment" dialog still asks for a typed return id (PRU-46).
- Component-rating lock on screen: no assessment components are configured in this draft, so the panel showed none (server-checked in C2/C3).
- PFMI screens were not opened in a browser (unit test only).

## Section 0 in this draft (run it against the app before accepting)
- 0a: no approved assessment existed, so no starting entry.
- 0b: QA-F1 Institution A showed "2" from a draft; after Fix 8 it shows none until approval.
- 0c: that draft could not be approved as it stood (no filing, no reason).
- 0f: the Prudential Supervisor role held no view-all permission and no assignment (see PRU-43).

## Follow-ups (not built)
- **PRU-43** Read rule and work scope disagree: an officer whose role scope is "all institutions" can prepare, review and approve, but reads prudential records (and so the risk of record) only with the view-all permission or an assignment. Existing rule, not changed here; the fixtures grant view-all to the test roles.
- **PRU-44** The person who submits is not treated as an author unless they also saved content.
- **PRU-45** Work-queue priority still reads the newest assessment rating (kept out of this fix as agreed).
- **PRU-46** "New assessment" asks for a typed return id; there is no filing picker and no unlink control, so "No filing relied on" is offered only when no filing is linked.
- **PRU-47** Closing an approved assessment appears to be blocked by the older "finalised assessment is immutable" guard. Not exercised here; confirm and decide whether Close should exist.
- **PRU-48** Mark reviewed asks for a rationale on screen although the server does not require one (existing behaviour, left as is).
- **PRU-49** Suggestions and snapshots stored from the browser before this fix are kept as they are (Section 0e counts them).
- **PRU-50** Workspace dates display as "01 Apr 2026" rather than yyyy-mm-dd (existing shared formatter).
