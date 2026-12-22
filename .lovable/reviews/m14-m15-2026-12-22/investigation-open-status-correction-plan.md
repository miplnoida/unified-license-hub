# Conduct investigations saved in the unrecognised "open" state — impact assessment and correction plan

Status: for owner review. Nothing in this draft changes existing investigations (the automatic correction was removed from the draft's changes on 2026-12-22).

## What happened
Before this draft's fix, a newly opened conduct investigation was saved with the state `open`. The step engine only recognises `opened` (intake), so such a case shows no next step and cannot progress. New investigations are now saved as `opened`.

## Read-only impact assessment (run against the app's data; changes nothing)
```sql
SELECT status, count(*) FROM public.conduct_investigations GROUP BY status ORDER BY status;

SELECT i.code, i.created_at, i.opened_by, i.assigned_investigator, i.licensee_id, i.source_type, i.due_date
  FROM public.conduct_investigations i
 WHERE i.status = 'open'
 ORDER BY i.created_at;
```
In this draft the result is: 0 investigations in the `open` state (the one test case created before the fix was corrected during testing and is now closed; a second test case is in evidence gathering). The app's own data could not be read from this draft, so the count there is not known.

## Proposed correction (only after the owner has reviewed the list above)
1. Export the list from the second query and keep it with the approval.
2. For each listed investigation, confirm with the case owner that it should continue (some may be test or abandoned records that should be discontinued through the normal screen instead).
3. Apply, as one reviewed change, only to the approved case codes:
```sql
UPDATE public.conduct_investigations
   SET status = 'opened', updated_at = now()
 WHERE status = 'open' AND code = ANY (ARRAY[/* approved codes */]::text[]);
```
4. Record the correction in the audit trail with the approval reference.
5. Verify each corrected case shows "Intake and scoping" with its next steps, and that no other field changed.

## Undo
```sql
UPDATE public.conduct_investigations SET status = 'open' WHERE code = ANY (ARRAY[/* same codes */]::text[]) AND status = 'opened';
```
(Only valid while the cases have not been progressed further.)
