## Technical details

- Example data goes into `db/seed.sql` as plain inserts (accounts, role grants, institution, licence, complaint and redress types) and is applied once in a single transaction. Role grants follow the no-self-grant rule: granted by the test Super Administrator.
- Complaint, outcome and redress records are created only through the screens, never by direct inserts.
- Rules under test: `complaint_redress_save`, `complaint_redress_complete`, `complaint_redress_verify` (no Super Administrator exception), `complaint_outcome_gate`, `complaint_closure_readiness`, via `src/hooks/useComplaintOutcome.ts` and `src/components/complaints/outcome/*`.
- Server checks use read-only or negative API calls only.
- Any database change is recorded as a new migration (0288 onward) with forward and rollback copies under `.lovable/reviews/m14-m15-2026-12-22/sql/`; it reaches the app only if this draft is accepted. The draft's example data never moves to the app.
- AML/CFT freeze and unrelated modules untouched.
