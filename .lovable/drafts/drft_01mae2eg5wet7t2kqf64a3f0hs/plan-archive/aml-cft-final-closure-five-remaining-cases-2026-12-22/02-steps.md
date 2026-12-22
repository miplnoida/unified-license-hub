## Steps, in order

1. **Finish what is already built (about 10 min)**
   - Build and type check the three screen changes saved before the pause.
   - In the browser: starting an assessment where methodology, approved policy package and scoring set-up disagree is refused with a clear reason; a consistent set shows the confirmation line and continues.
   - "Copy from previous version" on the scoring set-up page creates a draft carrying bands, weights, matrix and response scores.

2. **One shared methodology version (about 25 min)**
   - Add "New version" and "Activate" to the methodology header, and a sector choice in the version details, so a new version of the AML/CFT methodology can be authored on screen.
   - Author one new version containing: questions and dimensions carried forward, at least one materiality rule, structured facts, and a source mapping for each fact.
   - Officer A submits; a different officer approves; activation supersedes the previous version, which stays readable.
   - Copy the scoring set-up to the new version and approve it; draft, approve and activate one policy package version naming this methodology.

3. **One connected assessment (about 20 min)**
   - T11-01-A/C: a new assessment pins the new package and methodology; an earlier assessment still shows its original versions after reload and for a second role; a mismatching package is refused.
   - T11-02-A: record facts so the materiality rule excludes some questions; only relevant questions are asked, and changing the fact brings them back.
   - T11-03-A/C: each fact is recorded with its source and source version, linked to registered evidence; a fact without a required source or with evidence from another institution is refused; trace persists across reload and roles.
   - Negative checks for each: maker cannot approve, read-only and institution users refused, signed-out refused.

4. **Supervisory-action access overlap (about 10 min)**
   - Keep one route for institutions: the scoped own-institution list. Return the table rule to staff-only reading.
   - Retest: institution user sees own actions, responds with a document, sees history and the regulator's review; another institution and an applicant see nothing; staff unchanged.

5. **Close out (about 15 min)**
   - Rule tests for each changed rule, the modules' verification script, build and type check.
   - Update the checkpoint, functional tracker, certification workbook (new version, earlier one untouched) and the consolidated 45-case report.
   - Write the undo script for the new structure changes and save all changes to history.

## Added checks (owner instructions, 05:55 UTC)

- **Activation needs independent approval on the server.** Activating as the author, or with no current approval by a different officer, is refused by the server command itself; tested by calling it directly as the maker, not only by a disabled button.
- **History is untouched by activation.** Before and after activating the new version, compare existing assessments: pinned methodology and policy package versions, fingerprints, calculation runs, approved ratings and published risk of record must be identical.
- **Supervisory actions, institution view.** As an institution user, confirm that draft or unissued actions do not appear in the list or by direct request, and that internal notes and staff-only fields are absent from what the institution receives; staff still see them.
- The roadmap is updated with these items as the first step of execution.
