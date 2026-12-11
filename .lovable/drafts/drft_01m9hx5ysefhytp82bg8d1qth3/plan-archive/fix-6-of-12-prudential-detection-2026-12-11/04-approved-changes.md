# Approved changes

## 1. The migration never fails on acceptance

- The duplicate check stays inside `prudential_action_issue` for `return_breach` and `ewi_alert`, always active, whether or not the index exists.
- The unique partial index on `prudential_actions` is created inside a guarded block: if no duplicate open actions exist it is created; if any exist the index is skipped, a `RAISE NOTICE` lists them (source type, source record, action references) and the migration continues.
- Same guard for every other new unique index that could meet existing rows: the breach-escalation index on `prudential_escalations`. The link list is a new empty table, so its unique rule cannot meet existing rows.
- The widened escalation link-type rule is additive (every existing value stays allowed), so it cannot fail on existing rows.
- Without the index, the routine check still refuses the second action; only two truly simultaneous requests could slip through. The review note records this, which indexes were created in this draft, and the read-only query to check the app before and after acceptance. A skipped index can be installed in a later fix once you resolve the duplicates.

## 2. between / outside with no upper value

- The shared rule returns a distinct outcome for this case. The run records the evaluation as "not evaluated: threshold missing upper value" with the metric, value and threshold version.
- Run results gain a `not_evaluated` count, also returned in the run summary and audit entry (stored in the run's result; no new column on the run table).
- No breach, warning, notice or escalation is created for it, and it is not counted as "within tolerance".
- Verification case added: a `between` threshold with no upper value gives exactly this outcome and count.

## 3. Detection on acceptance (confirmed from the code read)

- `trg_prudential_detect_on_acceptance` on filing versions runs the engine the moment a version becomes accepted, for the accepted version. This fix does not change it.
- If that automatic run fails, the trigger records a failed run with the error and the acceptance still goes through; the daily accepted-only sweep is then the backstop that picks the version up.
- The review note states both points, and the requested test shows the breach and escalation created by the acceptance itself before any sweep runs.
