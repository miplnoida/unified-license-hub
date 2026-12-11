# Fix 10 of 12 — Group consolidation (PRU-21)

No existing snapshot, score or alert is changed. Existing methodology records are not changed.

## What was found (read from the current routines and screens)

1. Unaccepted submissions are used. The member figures routine takes Accepted, Submitted and Under review versions (Accepted only preferred, not required).
2. Reported amounts are never consolidated. The same routine reads only calculated measurements (the ratios). Reported amounts such as Total assets, Total capital, Gross loans are ignored, so a methodology rule on an amount produces no line.
3. "Consolidated" ratios are averages of member ratios weighted by ownership percentage (or a sum of ratios when the rule says "sum").
4. Eliminations are subtracted from ratios. The total of all intragroup exposures of the eliminated types is subtracted, as one currency figure, from every line marked "Net off intra-group" — including percentage lines.
5. Each recompute overwrites the period's single snapshot and the period's single group score. No earlier result is kept.
6. Snapshots and group scores can be written directly by any officer with group edit rights, without the recompute routine.
7. The Recompute button is hidden by a screen check only; it has no permission wrapper. The server accepts prudential "edit" or "workflow action".
8. The starting methodology in the Create Group wizard refers to "CAR", which is not a measurement code (the code is CAPITAL_ADEQUACY_RATIO).
9. This draft's data has no groups, snapshots, scores or exposures, so nothing here is re-judged; Section 0 lists what exists in the app.

## What changes

- Source: for each consolidated member and period, only the latest ACCEPTED version of each return is read. Submitted, under-review, draft, rejected and withdrawn versions are never used.
- Amounts: each reported amount is summed across members. A fully consolidated member counts at 100%; a proportional member at its ownership share. Excluded members are left out.
- Eliminations: taken off reported amounts only, and only for amounts the methodology marks "eliminate". A rule that marks a ratio is ignored and reported as a warning on the run.
- Ratios: recalculated from the consolidated amounts (after eliminations) with the same formula rules and the same arithmetic routine a single return uses. No ratio is averaged. A percentage a member typed in directly, with no formula, is not consolidated and is shown as such.
- Runs: every recompute is stored as a numbered, unchangeable run in a new group_consolidation_runs table, with the members and versions used, each amount (gross, eliminated, consolidated, contributors), each ratio (formula, inputs, value), warnings, the methodology version, the score and who ran it. The period's snapshot is updated to show the latest run and points to it.
- Existing snapshots stay as they are, with no run. On screen they are labelled "Calculated with the earlier method (averages of member ratios)" until someone recomputes the period.
- Group score and alerts: calculated as today (member risk scores plus the exposure uplift). The score of each recompute is also stored in the run.
- Direct writes to snapshots, group scores and runs from a signed-in user are refused; only the recompute routine writes them. No screen writes them today (checked: the screens only read them).

## Screens

- Group profile, Consolidated tab: two tables — "Consolidated amounts" (gross, eliminated, consolidated, members counted) and "Ratios" (formula, consolidated value, inputs). Warnings for the run shown above them.
- Group profile, History tab: lists runs (number, period, members, methodology version, date, who), newest first; earlier snapshots without a run stay listed with the label above.
- Recompute button shown for prudential_supervision.edit or workflow_action, matching the server (see Approved changes).
- Methodology editor: the "Aggregation" choice is replaced by a note ("Amounts are summed; ratios are recalculated from the consolidated amounts"); "Net off intra-group" is offered for amounts only. Stored methodologies are not rewritten.
- Create Group wizard: the starting methodology no longer lists "CAR".

## Decisions (all answered)

1. How an elimination is matched to an amount — answered, see Decisions.
2. Whether equity-method members are summed — answered, see Decisions.
3. What to show when a ratio's inputs do not cover the same members — answered, see Decisions.

## Not in this fix (follow-ups for the review note)

- Conversion between currencies (mixed-currency amounts are withheld, see Approved changes).
- Membership is judged on today's date, not at period end (unchanged; the run records the members used).
- The large-exposure threshold still cannot find group capital because it looks among calculated measurements only (unchanged, so alerts do not change).
- Methodology save is two direct writes from the browser with no second person (unchanged).
- Group alert acknowledgement is a direct write from the browser (unchanged).

## Order and numbering

Fix 9 is still parked (drafted, not applied, waiting for your answer on its design). Fix 10 takes the next free migration number when it is built; if Fix 9 is built afterwards it takes the number after that. The two fixes touch different routines.
