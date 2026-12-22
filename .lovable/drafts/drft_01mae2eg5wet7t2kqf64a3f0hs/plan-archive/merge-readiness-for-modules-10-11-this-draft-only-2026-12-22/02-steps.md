## Steps

1. **Update the draft from the app.** Bring the app's latest saved version into this draft. The draft's own data is kept; nothing is reset. The update lands after the turn that requests it, so the remaining steps run in the turn that follows, without a question in between.
2. **Keep the app's side untouched.** The app's 0180-0192 files, their records and its other code are taken exactly as they are.
3. **Renumber the draft's eleven changes** to 0193-0203 in the original order: file names, numbering records, the per-change structure records and the chain that links each record to the one before it (0193 follows the app's 0192). Dates are kept.
4. **Update references.** Rule tests, the rule verification script, the database working rules, tracker, roadmap, checkpoint, the 45-case report and the review notes are changed to the new numbers, with the old-to-new mapping recorded once. The project keeps no separate rollback scripts for these changes; the mapping note records how each would be reversed.
5. **Merge the shared files.** Tracker, roadmap and working rules keep both sides' entries. The generated data types file is regenerated, not hand-merged.
6. **Bring the app's thirteen changes into this draft's data.** They are dated earlier than changes already run here, so they would otherwise be passed over. Inspect the draft's change history and apply the governed repair so the post-licence screens in this draft run on the same structure as the app. If the repair cannot apply them, this is reported as a limit of the smoke test, not of acceptance (the app already has them).
7. **Historical assessments and the source rule.** Confirm by reading and by screen that:
   - the approved and published assessment and the superseded one still open, show their rating, pinned versions and lineage unchanged, and are not re-validated;
   - the assessment submitted before the rule cannot be approved as it stands and is corrected only through return for correction, completion of the source details and resubmission;
   - the rule adds only optional fields to existing records and rewrites no existing row.
8. **Checks.** Numbering integrity check, the Modules 10-11 rule tests plus the tests the app's side added for post-licence and fit-and-proper, the rule verification script, the build and type check.
9. **Screen smoke tests** with the existing QA accounts, one pass each, no new test data:
   - Prudential: return detail and measure links open for an officer;
   - AML/CFT: approved assessment opens with lineage; new-assessment dialog shows the policy basis line;
   - Supervisory actions: institution user sees only its own issued action with response history; regulator list opens;
   - Post-licence: New Post-Licence request opens and lists services; an existing request opens.
10. **Save** everything to the draft's history and issue the merge-readiness report: mapping, test results, remaining risks, and a clear safe / not safe to accept verdict.

## Deferred, not touched

- DEF-M11-09: the larger methodology's four inherited configuration faults (41 questions).

## Known risks carried into the report

- Assessments in the app that were submitted with facts before the source rule cannot be approved until returned and corrected. Their number in the app cannot be read from this draft.
- If further changes reach the app before acceptance, the block must be renumbered again.
