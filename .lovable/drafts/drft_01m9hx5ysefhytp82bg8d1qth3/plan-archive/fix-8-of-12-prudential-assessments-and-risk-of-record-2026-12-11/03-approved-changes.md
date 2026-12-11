# Changes you approved (these override the earlier sections where they differ)

1. **Backfill uses the publish rule.** For each institution the migration takes its approved or closed assessments and makes current the one with the latest period end, then the latest approval date. Only that one entry is created per institution, as instructed.

2. **Evidence frozen at submission.** The signal snapshot is built by the server when the filing is linked (preview), and built again and frozen on submission. Approval stores that submitted snapshot unchanged in the risk-of-record entry. At approval the server builds a fresh snapshot only to compare: if metric values or breaches differ, the evidence gains a note "changed since submission: ..." listing what changed; the submitted snapshot is not replaced. A return and resubmission freezes a new snapshot.

3. **Institution users cannot read the risk of record.**
   - Found: the general prudential read test (`can_read_prudential_entity`) also passes for a person who holds the prudential view permission and has an active link to the institution. So that test is not used for the new record.
   - The new table and its history routine use a stricter staff-only test (`prudential_risk_of_record_can_read`): Super Administrator, "view all entities", or prudential view plus a supervisory assignment to the institution. An institution link or membership never qualifies.
   - The Prudential state panel and overview read the rating through that same rule, so they return no rating to anyone who fails it. `entity_self_profile` (My Institution) is not touched and returns no rating.
   - Tested: a Primary User and a Secondary User of the institution, and a member with a current membership, each get no rows from the table and a refusal from the history routine (rolled-back server check plus a signed-in read-only call). Section 0 lists any institution-audience role that today holds the prudential view permission.

4. **Institutions list and sector risk included (display only).**
   - `prudential_entity_universe`: `latest_rating` comes from the current risk-of-record entry; `latest_rating_status` reads "approved" when there is one, otherwise empty.
   - `prudential_sector_risk`: the adverse-assessment figure becomes the number of institutions whose current risk-of-record rating is adverse (4 or 5), instead of counting assessments of any status created in the look-back window. Found while reading: today's test compares the whole rating text with "4"/"5", so ratings stored as "4 - Marginal" are never counted; the new figure reads the leading digit. This changes the number shown; nothing else in that routine changes.
   - Work-queue priority stays as it is (follow-up).

5. **Who counts as author.**
   - Recorded today: the creator (`created_by`); the first and last saver of each component rating (`created_by`, `updated_by`); every draft save and component save in the audit trail with the person (`prudential_assessment_draft_saved`, `prudential_component_rating_saved`).
   - Rule: one internal test, `prudential_assessment_is_author`, treats as author the creator and anyone found in those records. From this fix on, the save routines also record each contributor in a small list (`prudential_assessment_contributors`, no client access) so the rule does not depend on the audit trail for new work.
   - Review, return-from-review and approval are refused for any author; approval is also refused for the reviewer.
   - Not recorded as a separate fact, so listed as a follow-up: the person who pressed Submit, when they never saved content.

## Technical additions

- `prudential_risk_of_record_can_read(_user, _entity_id)`; table read rule and `prudential_risk_of_record_history` use it; `prudential_risk_of_record_current` runs with the caller's rights so the table rule applies.
- `prudential_assessment_contributors (assessment_id, user_id, first_saved_at, last_saved_at)`, written by `prudential_assessment_create`, `_save_draft`, `prudential_component_rating_save`.
- `prudential_assessment_snapshot_diff(_submitted, _fresh)` internal helper for the "changed since submission" note.
- `verify-fix08.sql` gains: Section 0 queries for institution-audience roles with prudential view, and for existing reviewed/approved assessments where a contributor is also reviewer or approver; Section 1 checks for portal-user refusals, contributor-as-reviewer refusal, snapshot freeze and change note, backfill choice by period then approval date, list and sector figures.
