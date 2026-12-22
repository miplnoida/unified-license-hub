# Technical details

- Step 1: diff `supervisory_methodology_question`, dimension and response-profile rows of `22891b66…` (2.0) against `1e248dc0…` (1.0); routine `supervisory_methodology_new_version`. Any fix is a forward migration (0184+) with a rule test.
- Step 3: activation via `supervisory_methodology_lifecycle` (0183); consistency via `supervisory_assessment_policy_basis_check_internal` (0181); scoring copy via 0182. Policy package gets a new version binding AML_TECH_CERT_METHOD, approved by a different officer.
- Step 5: one migration — `prudential_actions_read` staff-only; `par_read` / `pae_read` use `is_prudential_action_entity_user`; `my_supervisory_actions` and the response/evidence commands untouched. Fixture file under `/mnt/documents/.lovable/qa-fixtures/`, not `db/seed.sql`.
- Tests: extend `src/test/m10m11RulesMigration.test.ts` and `scripts/verify-m10-m11-rules.sql`; browser scripts in `/tmp/browser/m1011/`, copied to `.lovable/reviews/m10-m11/`.
- All configuration and assessment work goes through the screens with the QA accounts; direct calls only for read-only checks and refusal tests.
