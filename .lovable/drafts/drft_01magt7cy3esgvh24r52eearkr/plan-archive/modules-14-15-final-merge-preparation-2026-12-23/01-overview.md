# Modules 14–15: final merge preparation

Time box: 15–25 minutes. The 42 of 42 functional passes are kept; only affected checks are rerun. Nothing is accepted, merged, published or deployed.

## What I confirmed in this draft just now

- 0288 is the newest saved database change here, and the working tree is clean.
- Outcome, redress, reconsideration and quality-review records already follow the complaint's own access rule (added in 0288).
- These complaint records are still readable by any staff member holding the complaint view right, whatever the complaint's regulator: allegations and their history, evidence and its allegation links, correspondence, investigation plans and tasks, intake details, parties, respondents, contact preferences, jurisdiction assessments, factors and information requests, vulnerability assessments, triage evaluations, referrals, representations with their allegation links and events, information requests with their items, responses and allegation links, duplicate clusters and pairs, escalation cases and log, import batches and rows.
- Several of those (intake details, parties, respondents, contact preferences, jurisdiction and vulnerability assessments) also allow changes on the view right alone.
- The portfolio check returns "allowed" whenever a staff member has no active portfolio, so such staff are not limited by regulator.
- Complainant and institution read rules exist on evidence, correspondence, intake details, parties, respondents, representations and information requests; these must keep working.

## Steps

1. Close the High defect (one database change)
   - Every complaint child record listed above gets a restrictive read rule: the row is visible only when its parent complaint is visible to the caller. Records two steps away (items, responses, links, events, history) resolve through their parent to the complaint.
   - The same restrictive rule is applied to changes on the tables that allow writes on the view right, so a change needs both the existing right and access to that complaint.
   - Existing complainant and institution rules are left in place; because the new rule is restrictive and goes through the complaint, they keep working only for their own complaint or institution.
   - Complaint routines that run with owner rights and return child records are checked for a complaint-access test at the top; any that lack one get it in the same change.
   - Duplicate, escalation and import records with no single parent complaint are limited to rows whose complaints the caller can all read (imports: the batch's regulator).

2. Staff without a portfolio stay inside their regulator scope
   - Complaint reads change only: when a staff member has no applicable portfolio, the complaint must belong to a regulator in that person's authorised regulator scope (the existing regulator-authority check for the complaint view right). Super Administrator, an explicit view-all right and explicitly assigned cross-regulator scope continue to pass.
   - The shared portfolio routine used by other modules is not changed.

3. Verify with existing QA accounts (browser plus read-only and refusal requests)
   - Authorised: QA-B1 complaints officer and supervisor open CMP-2026-000001 and see allegations, evidence, correspondence, outcome and redress; complainant and institution user still see their own side.
   - Refused: other-regulator staff and a staff member with no portfolio get nothing for that complaint by screen, direct record request or routine, for each child record group.
   - Workflows: one short pass through outcome, redress verification, closure gate and enforcement referral to confirm nothing regressed; history and quality-review screen fixes confirmed on screen.

4. Jurisdiction rules
   - QA-B1 rules stay as example data in this draft only. The missing configuration in the app is written up as a separate dependency in the report; nothing is added to the app.

5. Refresh from the app's latest version
   - Request the refresh, then renumber this draft's 0288 and the new change to follow the app's newest entry, with later timestamps and linked snapshots, leaving every other developer's entries untouched; run the migration check until clean.

6. Checks
   - Focused complaint tests (extend the redress integrity test with child-record scope and the no-portfolio rule), type check and build entry, targeted browser regression from step 3.

7. Records
   - Workbook v20, tracker, defect register (High item closed; portfolio decision closed; jurisdiction dependency open), and one final merge-readiness report as PDF. Commit to this draft's history.
