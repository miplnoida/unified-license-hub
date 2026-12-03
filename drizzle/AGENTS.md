# drizzle (database migrations)

- Institution access by link or membership is decided only through `entity_link_current` / `entity_membership_current` (active or approved, started, not ended) — so an ended, expired or future-dated record never grants access; new access routines and read rules must call them.
- Complaint attachment finalisation accepts only the complainant, Super Administrator, in-regulator-scope staff with complaint standing and permission, or an institution user with a current link while that institution has an open request on the complaint — legacy role labels and institution membership alone never qualify.
- Quality-review rows in `complaint_closure_reviews` are written only by the closure and QA routines (no client INSERT; `complaint_record_closure_review` refuses `qa_*` decisions) — so separation of duties in `complaint_qa_record` cannot be bypassed.
- Supervisory reference tables (`supervisory_methodology_question_rule`, `supervisory_evidence_basis_type`) and their listing routines use the same read predicate as `supervisory_methodology_question` — never "any signed-in user".
- The simulated payment routine labels its payments `simulated` and refuses in a production environment; existing payment rows are never relabelled — legacy simulated `online` rows are recognised by `payment_is_simulated`.
