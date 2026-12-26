# Final main closure — defect classification, 2026-12-26

No historical finding has been ignored, deleted or relabelled resolved without evidence.

| Area | Classification | Outcome |
|---|---|---|
| Executive route versus navigation | Confirmed presentation mismatch: /executive route requires admin_dashboard, map said report_management | Map aligned to unchanged route guard; route coverage passes. No new permission or server rule. Undo: restore this map entry from pre-change commit. |
| Profile password tests | Obsolete harness: new notification permission hook required QueryClient; unrelated permission hook was not isolated | Added fresh provider and isolated unrelated notification gate; exact required/whitespace assertions unchanged; main browser confirms blank-field errors. No password command changed. |
| Registration document test | Obsolete button name; app correctly names built-in file checks | Name corrected; format/size/picker/error assertions preserved. |
| Registration binding test | Obsolete literal error expectation; implementation intentionally uses uniform refusal for expired/missing/other-browser OTP | Replaced literal with actual 24-hour expiry, binding and uniform-refusal checks; account/evidence checks unchanged. No endpoint/security change. |
| CSV scan | False positive: fileReview.ts declares CSV MIME for uploaded-file viewing, generates no exports | Narrow exemption with assertion that it never constructs/writes a download; formula-injection and all actual-export checks remain. |
| Services master test | Obsolete working-regulator-filter expectation conflicts with owner rule that readable config/services remain visible | Assert unfiltered services call, retaining duplicate/ownership/parent/read-only tests. No list query or business rule changed. |
| RBAC action coverage | Five failing requirements; mixed UI affordances, external self-service, true permissions and frozen AML controls | Unresolved. Never mark data-rbac as authority or add guessed permission gates. Needs per-site comparison with command authority, not a scanner-only fix. |
| Permission catalogue | Three failing requirements: four referenced keys absent, four orphan dispositions missing, six stale dispositions | Unresolved. Do not silently create permissions, weaken coverage floors or relabel lifecycle actions as unrelated privileges. |
| AML portfolio | Source-confirmed broad-all-grant exposure path: supervision_entity_in_scope exempts AML/AML_CFT, module_follows_regulator omits aml_supervision; qualified all grants can avoid regulator scope before remaining portfolio checks | Frozen; no code/configuration change. No new authenticated cross-regulator persona reproduction. Proposed correction must be report-local and independently approved. |

## Smallest proposed frozen correction — not implemented
Add an explicit AML portfolio institution/regulator visibility predicate in the existing report's population admission path (including outcome totals/export). Preserve Super Administrator and explicitly authorised enterprise cross-domain coverage. Do not globally redefine existing AML record access or infer licensing responsibilities as AML authority.

Affected regression scope: two regulators, in-scope/out-of-scope/unknown institution, home regulator and explicit AML portfolio, licensing-only cross-regulator responsibility, ended/future responsibility, explicit enterprise view, Super Administrator, report/export/outcome population equality. Independently reproduce actual access before implementation; preserve all historical assessments/ratings/publications and frozen fixtures.

No new security policy is chosen here. All unresolved failures remain disclosed.
