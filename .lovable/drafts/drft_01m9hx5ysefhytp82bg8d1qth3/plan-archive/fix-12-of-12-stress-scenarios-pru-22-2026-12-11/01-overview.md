# Fix 12 of 12 — Stress scenarios (PRU-22)

New tables, routines and screens only. No existing table, routine, threshold, return, stress indicator or stress event changes.

## What exists today (read before planning)

- "Stress testing" is two things only: the Stress Indicators configuration page and the Stress Events tab on an institution. Both flag a value that was actually reported when it crosses an indicator. Nothing asks "what if".
- There is no scenario table, no scenario routine and no screen for scenarios.
- Ratios are calculated by one routine that writes its results straight into the return's stored figures. It cannot be pointed at shocked figures without writing to the return, so a scenario run needs its own read-only calculator that follows the same rules (same formula per measurement, same order, same decimal arithmetic, same treatment of a missing input).
- Thresholds are judged during detection by resolving the threshold for the institution's sector at the return's period end, then comparing with the shared level rule (warning / breach / upper bound). A scenario run can call the same two steps without changing them. Fix 9 is still parked, so threshold resolution is today's.
- This draft has 20 reported measurements, 5 calculated ratios with formulas, 1 threshold and 2 stress indicators.
- The Stress Indicators page's buttons carry only a label, not a real permission wrapper. Out of scope here (existing screen); listed as a follow-up.

## What will change for users

1. **Scenarios page** (new, under Prudential configuration, with the working regulator bar): list, create, edit, submit, approve, return, retire.
   - A scenario has a name, description, optional sector, and a list of shocks. Each shock names one reported measurement and a change: percent (for example −20%) or absolute (for example −5,000,000).
   - Shocks are accepted only on reported amounts. A calculated ratio cannot be shocked directly; the save is refused with a plain message.
   - Statuses: Draft → Pending approval → Approved, or Returned (with a reason) → Draft again; Approved → Retired.
   - Approve and Return need `prudential_supervision.manage_config` and a different person from anyone who created or edited the scenario. No Super Administrator exemption, as in Fixes 9 and 11.
   - An approved scenario is frozen. Changing it creates a new numbered version that starts as Draft and needs its own approval; the approved version keeps working until the new one is approved.
2. **Run a scenario** from the institution's Stress tab (new "Scenario runs" card): choose an approved scenario and, when the institution files more than one type of return, the return type; click Run.
   - The run takes the institution's latest accepted return of that type, copies its reported figures into the run, applies the shocks to the copy, recalculates the ratios and judges them against the thresholds in force.
   - Nothing in the return changes. A run creates no breach, alert, stress event, supervisory action or notification, and never touches the risk of record.
3. **Run result** (opened from the list of runs): for each measurement the reported value, the shock applied and the shocked value; for each ratio the reported ratio, the ratio after the shock, the threshold used and the outcome before and after (within limits / warning / breach / not available). Both are judged against the thresholds in force on the day of the run; a note appears when these differ from the ones in force at the return's period end.
   - A shock on a measurement the return did not report is shown as "Not applied: not reported", and a ratio missing an input is "Not available", naming the input.
4. **Every run is kept**, numbered per institution, and cannot be changed or deleted. It stores the scenario version and its shocks, the return and version used, the reported figures, the formulas used and the thresholds used, so the same result can be recalculated later even if formulas or thresholds change. A "Check reproduction" action recalculates from the stored inputs and reports whether the result matches.

## Not included (follow-ups)

- Running one scenario across a whole sector or a financial group.
- Shocks that vary over several periods, or shocks defined on ratios.
- Export of a run to PDF or Excel.
- Real permission wrappers on the existing Stress Indicators page.
