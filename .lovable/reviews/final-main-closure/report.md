# OLRAS — Main configuration and production-readiness report

2026-12-26 · Main baseline `455c0f927` · Recommendation **PRODUCTION NO-GO**

## 1. Saved employee roles and responsibilities
No administrator configuration was changed during this run. The user confirmed Rohit had personally signed in at 05:47 UTC, but subsequent supported session checks at 05:47:50 and 05:50:35 still identified Anisha's account (the browser displayed Kumari Anisha, not staff Anisha Thakur). The required personally authenticated Rohit session was not available to the agent. No named-user impersonation, direct configuration write, broader-role substitution or credential reset was attempted.

Read-only current state:
- **Aarti Saraswat:** Licensing Analyst retained; no recorded portfolio. Approved Licensing Officer — Licensing Operations exists with exactly eight specified permissions and zero active holders.
- **Anisha Thakur:** Licensing Supervisor retained; active Licensing & Authorisation responsibility for International Bank Regulators, International Banks / AI Investment / International Peace place. Approved Approver — Licensing Decisions exists with exactly twelve specified permissions and zero active holders. Kumari Anisha was not modified.
- Both existing LEAD duties are present: Apex Education & Training; International Bank Regulators International Banks. No enforcement configuration rows exist in regulator_mandate_enforcement; nothing was activated.
- Real Estate remains active with no sector owning regulator. All ten named Saint Lucia sectors are active; RT- Information Technology is another active Apex sector but is not approved for these grants.

### Exact remaining screen actions, for Rohit personally
In main preview, open **Administration → People & Access → Operating Structure → People & Responsibilities**.

For every entry use **Add responsibility → A sector → Selected areas of work → Licensing & Authorisation only**. Never leave Full responsibility selected. Reload after every save, confirm the regulator heading and retain already selected sectors.

**Aarti**
1. Add Education & Training; edit the Apex card to include Real Estate under explicitly selected Apex.
2. Add AI Investment under International Bank Regulators.
3. Add Credit Unions; edit the Saint Lucia card to include Domestic Insurance & Pension, Internation Services, International Insurance, International Mutual Funds, Money Services Business, Registered Agents & Trustees, Saint Lucia Development Bank, Virtual Asset Business and Demo sector — ten individually selected sectors, not All sectors.

**Anisha Thakur, Licensing Supervisor**
1. Preserve her existing International Bank Regulators card and its three sectors exactly.
2. Add Education & Training; edit the Apex card to include Real Estate under explicitly selected Apex.
3. Add Credit Unions; edit Saint Lucia to include the same other eight sectors, excluding Demo sector.

Open **Administration → People & Access → Employees → person's row menu → Edit roles**. Keep Aarti's Licensing Analyst and add only **Licensing Officer — Licensing Operations**. Keep Anisha's Licensing Supervisor and add only **Approver — Licensing Decisions**. Do not add similarly named standard roles. Confirm exact eight/twelve permission lists before saving.

Do not set Aarti's home regulator, change Anisha's home regulator, change Real Estate ownership, recreate duties/workflows or activate enforcement. Aarti must personally complete initial password change. A refusal is a blocker, not permission to bypass. After saving reload roles/portfolios, inspect Rohit audit attribution, duplicates, exact effective dates and unchanged existing permissions; then verify each person's own access.

## 2. Coverage and independent approval
A read-only table projection found **20 non-draft, nonterminal records** after excluding QA-identity applicants and VRF records. One further record, APP-2026-002071, belongs to QA-B1 Regulator and is excluded from business work. The resulting **19 business records** match the earlier projection: **Aarti 17/19; Anisha 14/19** under the approved future entries.

These are sector/regulator matches, NOT actual saved authority or independent-stage certification. The responsibilities and restricted-role grants are not yet saved, so the agent cannot certify either employee's proposed operational access.

APP-2026-000163 (Saint Lucia Merchant Bank) and APP-2026-002015 (Commercial Bank, no regulator) match neither approved future scope. Anisha additionally excludes Demo-sector APP-2026-002025, 002035 and 002040. No ownership or application record was changed to force coverage.

Existing exact Officer/Approver role holders found are QA-E4 Officer, Certification - Licensing Officer and QA-E4 Approver. They do not establish real operational staffing. The four named applications' two stages explicitly include the approved custom role IDs, but both custom roles have zero holders. Real-employee independent approval remains unverified until approved grants, scope and separate-person QA checks are completed.

## 3. Master certification counts
**Before v25:** 362/369 PASS; 1 Partial; 3 Blocked; 3 Not tested. PASS environment: 254 main, 108 isolated draft.

**Reconciled v26:** **364/369 PASS; 2 Partial; 3 Blocked; 0 Not tested.** PASS environment: **254 main, 110 isolated draft**. No old PASS was promoted to main verification. The increase is restored evidence for T01-04-B/C, not newly executed main journeys. All 369 case IDs and historical rows are retained. Separate regulator-sector checks are not added to this denominator.

## 4. Remaining individual master cases
| Case | Status | Exact remaining evidence |
|---|---|---|
| T01-04-A | Partial — historical isolated draft | Non-AML policy lifecycle/history evidence exists; simulation and full independent main journey have not been demonstrated. No main QA policy was created, no parallel engine or frozen AML integration was added. |
| T19-06-A | Blocked | Latest backup/retention, integrity, authorised separate restore, representative reconciliation, recovery time/point and availability proof. |
| T19-06-B | Blocked | Negative authorisation/invalid-restore checks in that safe separate environment. |
| T19-06-C | Blocked | Restored environment persistence, configuration/permissions/history and functional availability proof. |
| T19-07-A | Partial | Repeated safe 20-session results meeting workbook targets; current telemetry review alone is not PASS. No approved isolated environment was supplied. |

T01-04-B/C restored PASS only from `.lovable/reviews/staff-sectors/cases/T01-04.txt`, results.md and recorded next-role/register evidence. No new main browser simulation or policy write journey is claimed.

## 5. Regulator-sector result
Historical accepted implementation result remains **99/100**. E-04 remains **INCOMPLETE**. Three actual `sla-escalation-sweep-15min` scheduler runs succeeded at 05:15, 05:30 and 05:45 UTC. This proves scheduling occurs, not that the required QA deadline/recipient/deduplication scenario passed.

The existing active QA workflow found has no due_at, so it cannot supply a genuine elapsed-deadline proof. Continuation requires an authorised QA persona starting the approved QA workflow through its normal screens, retaining its configured SLA; record its genuine deadline and inspect the first and second scheduled runs after that deadline. No deadline was moved, global schedule changed or worker manually dispatched. Nothing continues automatically after this turn.

## 6. Automated tests and build
- Initial targeted non-AML tests: 24/39 PASS, 15 failures.
- Corrected targeted files: **28/28 PASS**.
- Final current main full suite: **3,661/3,671 PASS; 10 FAIL; 0 pending**. The earlier accepted report's 3,652/3,669 is historical; the current suite contains two more total tests. Seven previously recorded failures no longer occur. No test was skipped/deleted or threshold weakened.
- Remaining ten: two AML surface assertions (unchanged under freeze), five RBAC action-coverage assertions and three permission-catalogue integrity assertions.
- Latest platform build/typecheck entries report **build OK** after changes. A separate production bundle build was not run; no production deployment is claimed.
- Main browser verifies all three blank Profile password fields report individual invalid state without attempting a credential change. The current institution user remains refused at /executive.

## 7. Changes and unresolved defects
The only application-code change aligns `/executive` navigation's module to its existing `admin_dashboard` route guard. The server authority, route guard and roles remain unchanged. Route coverage passes. Rollback: restore that map entry from baseline commit `455c0f927`.

Five test files were corrected for evidenced obsolete assumptions: fresh query provider/isolated unrelated notification gate; current file-check button name; shared OTP expiry/binding refusal instead of obsolete error text; CSV MIME-only helper exclusion guarded against ever becoming an exporter; unfiltered Services master read required by the owner's configuration visibility rule. All password, upload-binding and formula-safety expectations remain substantive.

Unresolved RBAC coverage contains a mixture of in-memory editing controls, external self-service, scope-controlled downloads, protected real actions and frozen AML controls. No marker-only fix or guessed permission was applied. Permission catalogue mismatches require exact command-authority diagnosis; no new permission policy, role definition or disposition claim was fabricated. Detailed failure evidence is saved with the report.

## 8. Backup, recovery, performance and scheduler
Official Cloud documentation confirms daily backups with roughly 14-day retention under **More → Database → Manage → Backups**. Actual newest backup timestamp/retention state was not retrieved in this run. Built-in restore replaces the same database; no separate restore target is offered there. Never click Restore to this backup on main for certification.

Shortest safe recovery path: owner records backup metadata; export a copy via **More → Database → Manage → Settings → Export project data → Export → Start export**, download the completed archive from Storage, and provide an authorised separate non-production PostgreSQL destination and restore access. Database exports exclude storage files, secrets, functions and sign-in-provider setup; availability certification must account for them separately. This run did not request an export or restore. Targets remain RPO ≤24h, RTO ≤4h.

Performance evidence remains the historical one clean mixed 20-session run followed by interrupted repeat runs; it is not repeatable PASS. No production load test, compute resize or destructive restore occurred. An approved isolated environment is required for further load certification. Actual scheduler success is documented in section 5, distinct from E-04 completion.

QA notification safety was checked read-only: 319 stamped QA-origin queue rows are dispatched; the queue trigger exists, and dispatcher code reads durable origin and withholds external email for QA/unknown events. This is wiring evidence, not proof of provider delivery or a fresh end-to-end notification run. No email/payment/external-service call was initiated by this run.

Source: https://docs.lovable.dev/features/database-backups

## 9. Pending business decisions
- APP-2026-002033 has an existing XCD 50 pending-verification payment with Finance pending; other initiated/cancelled rows are history, not grounds for a second payment.
- APP-2026-002027 has a completed XCD 50 payment, verification approved and Finance verified.
- Education & Training Fit & Proper policy decision remains outstanding.
- AI Investment fee and Fit & Proper decisions remain outstanding; no fee was invented or payment waived.

All four applications remain submitted at **Licensing Officer Review**. Their answers, ownership, submission dates and payments were not changed. Final business-readiness is not certified from stage eligibility alone.

## 10. Main manual-QA checklist
1. Rohit personally saves the exact approved portfolios and restricted grants; reload and inspect audit.
2. Aarti completes her own forced password change and signs in normally; Anisha signs in as the correct employee.
3. With separate authorised QA applicant/officer/approver identities, demonstrate officer review, independent final decision, no skipped review and self-approval refusal including applicable Super Administrator paths.
4. Verify other-regulator/outside-sector/future/ended portfolio denials and preservation of existing legitimate cross-module rights.
5. Verify Apex Real Estate access and refusal of Saint Lucia Real Estate under the Apex-only grant; keep sector ownership empty.
6. Recheck Finance/applicant/institution/read-only users, forms/fees/workflow selection and issuance without progressing real applications.
7. Complete non-AML simulation, isolated recovery/load, genuine E-04 timing and targeted security rechecks.

These seven steps are remaining checks, not passed results. No separate QA personas were signed in during this run, so affected independent journeys remain outstanding.

## 11. Production blockers
Administrator session/configuration; real independent staffing verification; T01-04-A simulation; three restore cases; reliable 20-session performance; E-04 timed recipients/deduplication; ten automated failures/permission diagnosis; frozen AML portfolio visibility; authorised Finance, fee and Fit & Proper decisions.

Frozen AML source diagnosis: `supervision_entity_in_scope` returns true for AML/AML_CFT, while `module_follows_regulator` omits AML modules. The report loops institutions through monitoring admission; a qualified all grant can avoid regulator scope before remaining portfolio checks. This is source-confirmed broad access risk, not a new authenticated out-of-regulator reproduction. No AML code, policy or fixture was changed.

Smallest proposed correction, awaiting separate approval: report-local AML institution/regulator admission shared by report/export/outcome totals; preserve explicit enterprise authority and Super Administrator, without globally altering AML record access. Regression scope is recorded in the companion defect register.

## 12. Final recommendation
**PRODUCTION NO-GO.** Accepted implementation and 364 evidenced cases do not establish operational readiness. Safe independent verification and evidence reconciliation are complete for the checks explicitly stated; remaining configuration and mandatory gates are held at their real dependencies. Nothing was accepted, merged, published or deployed automatically.
