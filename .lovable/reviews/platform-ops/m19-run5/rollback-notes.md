# Module 19 run 5 (23 Dec 2026, 12:31-13:05 UTC)

- 0318/0319 `fp_caller_reads_any(uuid)` + restrictive SELECT policy `fp_caller_gate` on fp_individuals, fp_assessments, fp_findings, fp_conditions. The gate is a necessary condition of the existing rules (proof in the function comments); 46 of 46 test accounts identical before/after. Rollback: `DROP POLICY fp_caller_gate` on the four tables, then drop the function. No rows changed.
- If a Fit & Proper read rule is ever widened (new permission, new route to a record), widen `fp_caller_reads_any` in the same change.
- Incident DEF-E3-309: live service degraded/unavailable about 12:49-12:58 UTC during three back-to-back 20-session runs; database restarted itself 12:58:19 UTC; counts unchanged (106 / 128 / 97); jobs ran 13:00. Cause not confirmed (logs unavailable). No further load runs at the current server size.
- Owner decisions 12:33 UTC: T19-06-A/B/C stay Blocked; tuning only, no larger server.
