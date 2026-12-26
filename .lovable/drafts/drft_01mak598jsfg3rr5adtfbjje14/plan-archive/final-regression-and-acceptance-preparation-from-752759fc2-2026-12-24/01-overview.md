# Final regression and acceptance preparation, from `752759fc2`

You have already approved this scope in chat, and your eight safeguards are included. The card's Approve button only lifts the edit lock, and execution then runs without another planning cycle. The completed licensing journeys are retested only where a Finance, ownership or access fix affects them.

## What today's checks found

| Issue | Cause | Fix |
|---|---|---|
| Staff see another regulator's institutions | Two separate routes. Some roles hold the explicit right "view all institutions". Others get the same reach only from a general "all" setting, and the rule never checks the regulator. | Keep the explicit right. Close the second route. |
| Finance sees no applicant name or application number | Payments reads both from the full application record, which Finance rightly cannot open. | Show only the number, licence type and applicant name, and only for payments that officer may already verify. The server enforces this, including for searches, exports and direct requests. |
| 362 versus 365 passes | A saved note says T01-04-A/B/C were run on 23 December and recorded in a "Modules 01-02 run" sheet. The version 25 workbook in your Files has no such sheet and lists them as not tested. That accounts for the three. | Trace the original results. If the evidence is not sufficient, rerun the three cases on a non-AML policy and record the new result. |
| Slow application queue | It works out names, deadlines and priority for every application before showing one page. | Work out the costly details only where needed, with the same access checks and identical results, filters, order, pages, counts and priorities. |

## Institution access rule

- **Kept:** Super Administrators, roles holding "view all institutions", supervisors assigned to that institution, and the institution's own users.
- **Changed:** any other staff member sees an institution only if they are authorised for at least one of its regulators.
- **No regulator found for an institution:** visible only to the "kept" group above. Its licence and application records are checked first.
- **Unchanged:** managing portal users still needs authority over all of the institution's regulators.
- **"View all institutions" opens the institution record only.** It never opens restricted applications, confidential documents, financial records, assessments, enforcement records or any action on them. Each of those keeps its own check, and any that currently relies on this right alone is closed.
- **You should know:** Licensing Officers and Fit & Proper staff hold the explicit right today, so they will still see other regulators' institutions. No role permission is changed here. If you don't want that, it is a separate role setting for you to decide.
