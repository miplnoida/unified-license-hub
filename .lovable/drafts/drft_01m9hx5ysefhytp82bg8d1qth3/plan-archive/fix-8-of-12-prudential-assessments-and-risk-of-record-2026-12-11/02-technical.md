# Technical details

## Migration `0107_prudential_assessments_risk_of_record` (via the migration tool; journal + snapshot recorded by it)

Bodies of every replaced routine saved first under `.lovable/reviews/returns-prudential/before-0107/`. All routine changes use `CREATE OR REPLACE` with unchanged signatures, so grants stay.

**New table `prudential_risk_of_record`**
- `entity_id`, `version_number` (unique per entity), `assessment_id` (unique), `overall_rating`, `component_ratings jsonb`, `period_start`, `period_end`, `return_filing_id`, `return_filing_version_id`, `evidence jsonb` (filing reference, version number, signal snapshot, evidence refs), `reviewed_by`, `approved_by`, `approved_at`, `published_at`, `is_current`, `superseded_at`, `superseded_by`, `source` (`approval` | `backfill`).
- Partial unique index: one current entry per entity.
- RLS: read with the staff-only `prudential_risk_of_record_can_read`; no client write rule; guard trigger refuses `authenticated`/`anon` writes and refuses any change other than the supersession fields.
- Backfill: one row per entity from its `approved`/`closed` assessments, ordered by `period_end` then `approved_at`, `source = 'backfill'`, snapshot copied as stored.

**New columns on `prudential_assessments`** (additive, nullable; existing rows untouched): `no_filing_relied_on boolean default false`, `no_filing_reason text`. Set only through `prudential_assessment_save_draft` (reason at least 10 characters, refused while a filing is linked, refused outside draft/returned); added to the content write guard so a direct write cannot set them. Approval: linked accepted filing, or the mark with its reason, else `FILING_REQUIRED`. The case read model returns both so reviewer and approver see them.

**New internal routines (no client execute)**
- `prudential_assessment_signal_snapshot_build(_filing_id, _version_id)` — metrics from `return_metric_values` for that version, breaches from `v_prudential_current_breaches`, stress events, filing reference, `built_at`.
- `prudential_assessment_filing_bind_check(_entity_id, _filing_id)` — returns the version to bind or raises `FILING_NOT_OWNED` / `FILING_NOT_FOUND`.
- `prudential_risk_of_record_publish(_assessment_id)` — called only from the approval branch.
- `prudential_risk_of_record_current(_entity_id)` — STABLE reader used by the read models.
- `prudential_risk_of_record_history(_entity_id)` — client-callable, refuses without `can_read_prudential_entity`; returns version, period, rating, approval date, approver name, current flag, source.
- Current rule inside publish (entity-level advisory lock): the new entry becomes current when no current entry exists, or its `period_end` is later than the current one's, or the period is the same (re-assessment: later approval wins); otherwise it is stored with `is_current = false`. A missing period end sorts earliest.

**Replaced routines**
- `prudential_assessment_create` / `_save_draft`: ignore `_auto_suggested_rating`, `_signal_snapshot`, patch keys `auto_suggested_rating`, `signal_snapshot`, `return_filing_version_id`; bind check; snapshot built server-side; the "override justification" rule applies only to rows that already hold a stored suggestion.
- `prudential_component_rating_save`: only in `draft` / `returned_for_revision`; ignores suggestion parameters on insert, never alters a stored one.
- `tg_pacr_finalised_guard`: also refuses changes while `submitted` / `reviewed`.
- `prudential_assessment_transition`: reviewer ≠ author (`REVIEWER_IS_AUTHOR`); approve only from `reviewed`; approver ≠ author, ≠ reviewer (`APPROVER_IS_AUTHOR` / `APPROVER_IS_REVIEWER`); on submit rebuild snapshot; on approve check accepted version (`FILING_VERSION_NOT_ACCEPTED`), then publish the risk-of-record row in the same transaction.
- `prudential_assessment_case`: Approve only at `reviewed`; each action carries `enabled` and `disabled_reason` for author/reviewer; adds `risk_of_record`.
- `prudential_entity_state`, `entity360_overview` (prudential block only): rating from `prudential_risk_of_record_current`; add `risk_of_record` (version, approved date, period) and `assessment_in_progress`.

## Frontend

- `prudentialPhase2.ts`: `isAssessmentEditable` = draft or returned only; tests updated.
- `AssessmentWorkspace.tsx`: Evidence tab gains the "No filing relied on" switch and reason (author only, while editable, save button on `record_camels_assessment`), shown read-only with the reason to reviewer and approver; no save before a stage action unless editable; stage buttons as `GuardedButton` on the server-supplied permission with the disabled reason; refusal codes mapped to plain wording.
- `CamelsComponentsPanel.tsx`: locked unless editable; save button as `GuardedButton` (`prudential_supervision.record_camels_assessment`, the permission the server checks); no suggestion sent.
- `usePrudentialSupervision.ts`, `prudentialGovernedOps.ts`, `usePrudentialPhase2.ts`: stop sending suggestion and snapshot.
- `EntityPrudentialStatePanel.tsx`, `Entity360Overview.tsx`, `PrudentialEntityProfile.tsx`: rating from the risk of record, with version and approval date; "Assessment in progress" line. The profile gains a read-only "Risk of record history" table (no new buttons).
- `PfmiAssessmentWizard.tsx`, `PfmiObservancePanel.tsx`: regulator's rating only; small pure helper with a unit test.
- New unit tests: editable states, PFMI rated count, risk-of-record display helper.

## Evidence and safety

- `verify-fix08.sql`: Section 0 read-only (assessments per status; entities that will get a backfilled entry; assessments bound to a filing of another institution or a non-accepted version; reviewed/approved rows where author = reviewer or approver; submitted rows that would now lock). Section 1 rolled back: every refusal above, publish and supersession (newer period, older period kept as history, same period re-assessment), the no-filing exception, backfill idempotence, direct-write refusals.
- `fix-08-fixtures.sql`, `rollback-0107.sql` (restores saved bodies; keeps the new table and its rows, since removing rows is destructive — noted), review note `fix-08-assessments-risk-of-record.md` with follow-ups.
- Browser journey as separate test officers: author submits, cannot review; reviewer reviews, cannot approve; approver approves; institution page shows the new entry; PFMI screen with self-rating only.
- Typecheck and full unit run compared with the baseline (9 failures in 3 files).
- Two new rules in `drizzle/AGENTS.md`: risk of record is written only by approval; assessment evidence snapshot is server-built.
