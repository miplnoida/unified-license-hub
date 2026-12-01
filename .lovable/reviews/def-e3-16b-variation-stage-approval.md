# DEF-E3-16b — second blocker when opening a variation

The approved change (source kind) is applied and worked: the first error is gone. Opening a variation now stops on a **second** rule of the same kind.

- **Exact error:** `new row for relation "license_lifecycle_matters" violates check constraint "license_lifecycle_matters_stage_check"`
- **Function:** `license_variation_operation`, operation `open` (unchanged).
- **Root cause:** it creates the matter at stage `ASSESSMENT`; the allowed stages are OPEN, NOTICE_OF_PROPOSED_ACTION, REPRESENTATION_WINDOW, EVIDENCE_REVIEW, VERIFICATION, SURRENDER_REVIEW, EXPIRY_REVIEW, DECISION_READY, DECIDED, CLOSED. No other function writes `ASSESSMENT`.
- **Checked:** every other fixed-list rule on the four tables the function writes to; no further mismatch found.
- **Impact:** nothing saved (0 variation rows). No existing row needs changing. No access rule or function changes.

## Proposed change (additive, same pattern as the approved one)
```sql
ALTER TABLE public.license_lifecycle_matters
  DROP CONSTRAINT license_lifecycle_matters_stage_check,
  ADD CONSTRAINT license_lifecycle_matters_stage_check CHECK (
    stage = ANY (ARRAY['OPEN','NOTICE_OF_PROPOSED_ACTION','REPRESENTATION_WINDOW','EVIDENCE_REVIEW',
      'VERIFICATION','SURRENDER_REVIEW','EXPIRY_REVIEW','DECISION_READY','DECIDED','CLOSED','ASSESSMENT']));
```
## Undo
```sql
ALTER TABLE public.license_lifecycle_matters
  DROP CONSTRAINT license_lifecycle_matters_stage_check,
  ADD CONSTRAINT license_lifecycle_matters_stage_check CHECK (
    stage = ANY (ARRAY['OPEN','NOTICE_OF_PROPOSED_ACTION','REPRESENTATION_WINDOW','EVIDENCE_REVIEW',
      'VERIFICATION','SURRENDER_REVIEW','EXPIRY_REVIEW','DECISION_READY','DECIDED','CLOSED']));
```
(Undo is valid while no matter sits at `ASSESSMENT`; a decided variation is moved to CLOSED by the function itself.)
