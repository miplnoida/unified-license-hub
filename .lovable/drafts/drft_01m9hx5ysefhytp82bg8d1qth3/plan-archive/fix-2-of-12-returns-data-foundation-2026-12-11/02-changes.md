## What will change

One new migration, `0101_returns_data_foundation`, using CREATE OR REPLACE so existing grants stay. It reaches the app only if this draft is accepted. No screen, button or permission changes.

### 1. RET-01 — metrics from the answers
`returns_extract_metrics` gains a second source, used only for metrics that `form_submission_values` did not supply:
- For each part of the return with an attached answer set, take the fields of the form version pinned on that part, find their binding (the field's linked definition, or the definition with the same template and field key), and read the answer for that field name from `response_data`.
- The value is stored by the metric's data type: numbers through the existing `returns_parse_numeric` (same parsing the validation rules already use), yes/no, date, or text. A blank or unreadable answer is stored as "not available".
- Source details (answer set, form version, field definition) are recorded as today. Legacy evidence rows are left untouched, as today.

### 2. RET-02 — answers lock when the version is sealed
- New guard trigger on `form_responses` for insert, update and delete. If the answer set belongs to a part of a return (by its `return_filing_requirement` link, or because a part points to it) and that version is anything other than Draft or Correction requested, the change is refused with `RETURN_LOCKED` (42501). Sealed means the same as in Fix 1: submitted, under review, accepted, rejected, superseded.
- Re-pointing an existing answer set to another part is refused when either side is sealed.
- Same exemption as the existing application lock: only the trusted backend with no signed-in user.
- `returns_attach_form_response` additionally requires that the answer set was created for that part (`entity_type`/`entity_id`), uses the part's form and pinned form version, and is not attached to a different part. Otherwise it refuses with a clear message. Caller and editable-version checks stay as they are.

### 3. PRU-32 — decimals
After inputs are substituted and the safe-character check has passed, every number in the resolved formula (inputs and constants) is cast to decimal before evaluation. `1200 / 10000 * 100` gives 12.

### 4. RET-15 / PRU-16 — which rules run, and in what order
`returns_calculate_metrics` will:
- use one rule per metric: the highest version among its active rules;
- consider only metrics that are active and effective on the reporting period's end date;
- run a rule only when every input belongs to this return, meaning the input metric is bound to a field of a form pinned on this version, already has a value on this version, or is produced by another rule that runs. Rules with an input from outside the return are skipped and write nothing;
- run in true dependency order (inputs first). Rules caught in a circular dependency are marked "error" with a plain reason instead of being evaluated;
- keep today's behaviour when an input belongs to the return but has no value (the rule's own "error" or "not available" setting).

### Screens
No screen change is required. The filing form is already read-only once the version is not editable; if a save is refused by the new lock, the existing error toast shows the server message.
