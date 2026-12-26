# Continue from the saved checkpoint: staff and sector responsibilities

This is your nine-point instruction with your added safeguards of 07:23 UTC. Approving it only lifts the edit lock so the work can resume. No redesign and no repeated analysis.

## Settled by read-only checks

1. **Checkpoint saved.** All current changes are in draft history as `bfe7f5551` (24 Dec 2026, 07:13 UTC). Nothing is unsaved.
2. **The four Master Configuration tests are outdated, not regressions.**
   - They expect a Regulator dropdown when creating or editing a sector. You had it removed on 14 Dec 2026 (sectors are master data with no regulator), and the tests were last changed on 10 Dec.
   - This draft did not touch that page.
   - They will be rewritten to assert the current rule. None will be deleted, skipped or loosened.
3. **One likely defect found.** A sector created since 14 Dec has no regulator, and the responsibility save refuses it with "No regulator is configured for this active sector". An officer could therefore not be given a newly created sector. The first step on this is to reproduce it on screen. If confirmed, these rules apply:
   - The officer's existing authorised organisation is used only when it is unambiguous and permitted.
   - If it is missing or ambiguous, the assignment is refused with a clear message. No regulator is ever picked for the officer.
   - The sector's regulator, ownership, application routing, forms, fees and workflows are never assigned or changed.
