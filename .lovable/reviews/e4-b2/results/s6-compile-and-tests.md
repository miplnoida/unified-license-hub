# S6 v3 - compile check and rolled-back refusal tests (2 Dec 2026)
Method: routines of `sql/v3/s6-entity-access-request-authority.sql` plus one synthetic QA request created inside a test cancelled at the end; nothing kept. The four corrected S2 scope routines were compiled in the same run.
| # | Check | Result |
|---|---|---|
| S0 | Institution cover: Super Admin / missing institution / unknown institution / missing actor | true / false / false / false |
| T1 | Signed-out review | REFUSED Authentication required |
| T2 | Staff without permission | REFUSED no permission |
| T3 | Permitted officer with no regulator | REFUSED outside regulator scope |
| T4 | Permitted officer of another regulator | REFUSED outside regulator scope |
| T5 | Permitted officer of the institution's regulator | allowed, UNDER_REVIEW |
| T6 | Reviewer also decides | REFUSED maker-checker |
| T7 | Target user from another institution | REFUSED does not belong to this institution |
| T8 | Primary role on an add-user request | REFUSED role does not match request type |
| T9 | Staff account as subject | REFUSED staff cannot be an institution user |
| T10 | Requester decides | REFUSED |
| T11 | Independent decider | allowed, APPROVED_PENDING_PROVISIONING |
Correction found during testing: `licensees.lead_regulator_id` holds an officer (user), not a regulator. S2, S3 and S6 v3 now resolve an institution's regulators through the existing `entity_regulator_bodies` rule. S13 (v2) still uses the old field and must be corrected before approval.

Owner decision (2 Dec, after these tests): an officer must cover ALL of an institution's regulators, not any one. The scope routine in S2 v3 and S6 v3 was changed accordingly (`&&` -> `<@`). The QA institution used above has exactly one regulator, so T3-T5 give the same result under either rule; the multi-regulator case and the changed routine have NOT been re-compiled or re-tested.
