# Fix 8 of 12 — Prudential assessments and risk of record

Existing assessments are not changed. The only rows written are the new risk-of-record rows described in item 1.

## What I found (read before changing anything)

| Item | Finding |
|---|---|
| PRU-05 | No prudential risk of record exists. The institution's Prudential state panel (`prudential_entity_state`) and the institution overview (`entity360_overview`) take the rating from the latest assessment by period in any status, drafts included. The prudential profile page shows the latest submitted, reviewed, approved or closed assessment. The existing `entity_risk_state` record is the AML/CFT one and is frozen. |
| PRU-06 | `prudential_assessment_create`, `prudential_assessment_save_draft` and `prudential_component_rating_save` store the suggestion and its source exactly as the browser sends them; create and save also store a browser-supplied signal snapshot. No screen sends a suggestion today, but the routines accept one. |
| PRU-07 | Create and save accept any filing id and any version id. Nothing checks that the filing belongs to the institution, that the version belongs to the filing, or that it is the accepted version at approval. |
| PRU-08 | The only separation rule is "the creator cannot approve". The creator can review their own assessment; approval is allowed straight from Submitted, skipping review; the reviewer can also approve; component ratings can still be saved while Submitted. |
| PRU-10 | The workspace treats Submitted as editable, so rating fields stay open and every stage button first tries a save the server refuses. The component panel locks only after approval. Review, Approve and Return buttons already exist at the right stages, driven by the server list and hidden behind `prudential_supervision.workflow_action`, which is the permission the server checks. In the payment-system (PFMI) assessment screen, a principle counts as "rated" when only the operator's self-assessment is filled in, so "Complete assessment" lights up and the server then refuses (the server already counts only the regulator's rating). |

## What will change

1. **Risk of record (PRU-05).** Approving an assessment publishes a new numbered risk-of-record entry for the institution: overall rating, component ratings, period, approver, reviewer, and the evidence relied on (the linked filing, its accepted version and the signal snapshot). Entries are never edited; a newer one supersedes the older. The Prudential state panel, the institution overview and the "Latest rating" card on the prudential profile read only this entry, and show "Not rated" when there is none, with a separate line when an assessment is in progress. During the migration, one entry is created for each institution's latest already-approved (approved or closed) assessment, marked as created from earlier records; it becomes the current entry (latest period end, then latest approval date).
2. **No suggestion; server-built snapshot (PRU-06).** The three routines ignore any suggestion, suggestion source or snapshot sent by the browser. The snapshot is built on the server from the linked filing (metric values, current breaches, stress events) when the filing is linked, and frozen on submission; approval stores that frozen snapshot (see approved changes). Suggestions already stored on existing assessments stay as they are.
3. **Own, accepted filing (PRU-07).** Linking is refused unless the filing belongs to the institution; the server picks the version itself (accepted version if there is one, otherwise the current one). Approval is refused unless an accepted filing of the institution is linked and the linked version is its accepted version; the refusal says to return the assessment so the author can refresh the link. Exception (your decision): the author may mark the assessment "No filing relied on" with a required reason. The mark and reason are frozen on submission, shown to the reviewer and approver, and stored in the risk-of-record evidence as "no filing relied on: <reason>". A linked filing and the mark cannot both be set. The approver must still be a different person; there is no approval without either a filing or a recorded reason.
4. **Separation of duties (PRU-08).** Review and return-from-review are refused for the author. Approval is allowed only from Reviewed, and refused for the author and for the reviewer. Component ratings are refused once submitted, for every route including direct table writes, until the assessment is returned. No Super Administrator exemption, in line with the existing author rule.
5. **Screens (PRU-10).** The workspace and component panel are read-only from submission until return. Stage buttons stay server-driven behind `workflow_action`; a button the signed-in person may not use (author or reviewer) shows disabled with the reason. In the PFMI screen only the regulator's rating counts as rated, in the progress bar, the list badges and the "Complete assessment" button.

## Not changed (logged as follow-ups in the review note)

- Work-queue priority still reads assessments directly.
- Reports and the assessment history table on the profile keep listing assessments with their status.

## Decisions

- No linked filing: decided — filing required, with the recorded "No filing relied on" exception above.
- Current rating: decided — the latest period stays current. An approval for an older period is kept as a numbered history entry and does not replace the current rating. When two approvals cover the same period, the more recent approval becomes current (a re-assessment). The institution's prudential profile shows the history with each entry's number, period, rating, approval date and approver, and marks the current one.

## Reaching your app

Accepting this draft brings these rules into your app with no extra step, and creates the risk-of-record entries from your app's own approved assessments at that moment. This draft's own data never moves to your app.
