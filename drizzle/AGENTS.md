# drizzle (database migrations)

- Institution access by link or membership is decided only through `entity_link_current` / `entity_membership_current` (active or approved, started, not ended) — so an ended, expired or future-dated record never grants access; new access routines and read rules must call them.
- Complaint attachment finalisation accepts only the complainant, Super Administrator, in-regulator-scope staff with complaint standing and permission, or an institution user with a current link while that institution has an open request on the complaint — legacy role labels and institution membership alone never qualify.
