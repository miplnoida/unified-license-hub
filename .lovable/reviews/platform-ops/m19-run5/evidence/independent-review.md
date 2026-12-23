## Review: Fit & Proper caller-level read gate (migrations 0318, 0319) on fp_individuals, fp_assessments, fp_findings, fp_conditions
Status: clean
Reviewed at: 53deb0865c2e79afc10e76a544b2cbd814c87b4f (3 files changed)

### Checks
- typecheck: passed — newest build log entry (2026-12-23T12:47:17Z) is "build OK"; the change is SQL only.

### Findings

### Open questions
- The existing rules were read from the migration files (0146, 0147, 0300, supabase 20260721134624 and 20260824154018), not from the live database. If the live database has a read rule on these four tables that no migration file contains, the gate was not compared against it; listing pg_policies for the four tables would settle it.

### Not reviewed
