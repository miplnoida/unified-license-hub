# Fit & Proper (Module 05) – one continuous execution cycle in this isolated draft

## What I confirmed before planning
- This draft has its own separate test data; nothing done here reaches the app or any other draft.
- Structure is complete for Fit & Proper: all 22 Fit & Proper record types, their access rules, the evidence file store and the five Fit & Proper background services are present and running in the draft.
- The draft starts almost empty: one sign-in (Super Admin, `demo@example.com`), six regulators including QA-B1, 69 roles including Fit & Proper Officer, Fit & Proper Supervisor and Committee Member, and two licensing-gate settings. There are no applications, individuals, assessments, committees, screening settings or decision rules yet.
- Email risk: the email sending key is available inside this draft and the list of protected test identities is empty here. So email safety is step 1, before any action that notifies.

## Scope: the 18 cases T05-01-A … T05-06-C
Current workbook status: 5 Pass, 2 Partial, 1 Blocked, 10 Not tested. Because this draft has no earlier records, all 18 are executed afresh, including the five already passed.

## Order of work

1. Email and outside-service safety (before anything else)
   - Register every test sign-in as a protected test identity and confirm with one harmless notice that it is held, not sent.
   - If holding cannot be proven, stop notifying actions and verify notices from the queue only. Screening uses the built-in checks; no outside provider is called.

2. Minimum test setup (20–30 minutes, temporary, this draft's data only)
   - Four separate people under QA-B1 only: Fit & Proper Officer, Fit & Proper Supervisor, two Committee Members (vote and recusal), plus one institution user. Reserved test addresses that cannot receive mail.
   - Role grants made as the Super Admin, never self-granted.
   - One QA institution with one licence and one application under QA-B1; screening settings, decision rule and one committee for QA-B1.
   - Created directly in this draft's data. The example-data file is not touched, no existing example rows are removed, and no test users are written into any file that could be merged.

3. DEF-E3-56 first
   - Before the grouped run, reproduce the disabled "Refer to committee" / "Record determination" actions after screening, find the cause and fix it, since later groups depend on it.

4. Lifecycle run in the browser, grouped to avoid repetition
   - Group 1 – T05-01 A/B/C: register individual, duplicate check, initiate case, link person to institution and application; refusals; reload and next-role read-back.
   - Group 2 – T05-02 A/B/C: declaration request, secure link, identity check, questionnaire, single use.
   - Group 3 – T05-03 A/B/C: screening, hits, source evidence upload, conflicts and qualifications, adverse finding with rationale; refusals.
   - Group 4 – T05-04 A/B/C: the known blocker (DEF-E3-56: "Refer to committee" and "Record determination" stay disabled after screening). Find the cause, fix, then votes, recusal, determination, override; approval, rejection and conditional approval on three individuals.
   - Group 5 – T05-05 A/B/C: conditions, evidence, due tasks, monitoring event, reassessment schedule.
   - Group 6 – T05-06 A/B/C: appointment and cessation, Approved Persons Register, Entity 360, licensing final-approval gate with Fit & Proper required, post-licence Key persons change.
   - Throughout: permissions per role, regulator isolation (a second regulator's officer sees nothing), audit history.

5. Fix and retest as defects appear
   - Root cause first; shared fix where the same fault exists elsewhere.
   - Any change to how data is structured or to server rules is recorded as a migration, so it carries into the app only if this draft is accepted. No temporary workarounds.
   - Small rule test added for each business rule changed; AML/CFT untouched.

6. Blockers
   - A case needing an outside dependency or a business decision is recorded with its exact requirement, and the run continues.
   - Any single issue without progress after 20–30 minutes is recorded and revisited after the remaining runnable cases.

7. Consolidated report (one, at the end)
   - Per case: ID, functionality, previous and current status, defects found and fixed, evidence (route, record reference, screenshot, read-back after reload).
   - Remaining blockers and what resolves each; affected files; database migrations; overall Fit & Proper completion.
   - Two separate columns: "Verified in isolated draft" and "Verified in main environment" (the latter stays Pending for everything in this run).
   - Existing main-environment results are kept as they are; draft results are recorded beside them, never as a downgrade.
   - No intermediate reports, no routine approval requests.

## Rules kept
- A case is Pass only with a real browser journey, saved data read back after reload, and the right status change. Code reading or page loading alone is never a Pass.
- No connection to, copying from or change to the app's real data.
- No real emails; no outside screening calls; no live charges.
- Nothing is merged, published or deployed without your approval.
- Target: 3–4 hours; functional completion over documentation.
- Accepting this draft later brings its code and structural changes into the app; the draft's own test data never moves.

## Technical details
- Draft database: 845 public tables, migration journal at 0131; psql can write rows but not structure, so structural changes use the migration tool.
- `db/seed.sql` and `db/snapshots` are not modified. Test users are created through the draft's local auth admin API (no email sent); other setup rows are written to the draft database only.
- Role rows respect `trg_sec_user_roles_no_self_grant`.
- QA holding: `qa_identity_registry` rows for the test users; proof via `notification_event_queue.qa_origin` and dispatcher result `qa_suppressed`.
- Browser checks: Python Playwright against `http://localhost:8080`, signing in per persona through the draft's local sign-in service.
- Evidence under `.lovable/reviews/results/fp-isolated-2026-12-21/`.
