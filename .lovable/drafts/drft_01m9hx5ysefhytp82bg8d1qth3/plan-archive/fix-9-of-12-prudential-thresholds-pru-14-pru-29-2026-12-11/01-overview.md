# Fix 9 of 12 — Prudential thresholds (PRU-14, PRU-29)

No existing threshold or published version is changed. Nothing here touches AML/CFT records.

## What I found (read today, nothing changed)

1. **Edits create versions at once, dated from the original start (PRU-14).** Every change to a value, comparator or unit fires an automatic step that closes the open version at "yesterday" and inserts a new one starting on the threshold's *original* start date. The two versions overlap, and breach detection picks the newest, so past periods are re-judged against the new value. Creating a threshold also publishes version 1 immediately.
2. **Publishing accepts any date.** The publish routine takes any effective date, past dates included, and the screen never asks for one.
3. **No separation of duties.** Nothing records who last changed a threshold, and the same person can edit and publish.
4. **New thresholds start active** (the dialog even has an Active switch, on by default).
5. **Optional values cannot be cleared.** Save keeps the old value whenever the new one is empty, so a warning value, upper value, end date or sector can never be removed.
6. **No comparator checks.** A "between" threshold can be saved without an upper value, a threshold can have neither a warning nor a breach value, and warning/breach can be the wrong way round.
7. **Unpublished values are already used.** Detection takes each value from the version *or, where the version's value is empty, from the editable row*; the return evaluation function and the detection snapshot read the editable row directly.
8. **Direct table writes.** Both tables have a rule letting anyone with configuration rights write to them directly. In this draft signed-in users can insert version rows directly (a back-dated version with no audit entry); your app's table rights may differ and will be listed read-only before acceptance.
9. **Delete.** The delete routine removes the threshold together with its versions. As the code reads, it is stopped by the append-only rule on versions with a raw error whenever a version exists — to be confirmed in the rolled-back checks.
10. **Rollback and Restore** each publish in one step by one person (rollback creates a version effective today; restore re-opens the last version). See the open question.
11. **Screen.** Add and Save carry only a label for `prudential_supervision.edit`; the server checks `prudential_supervision.manage_config`. Publish, Archive, Restore and Delete have no permission wrapper. The page has no working-regulator bar; thresholds carry no regulator, so I am leaving that as it is.

## What will change

### Editing no longer publishes
- The automatic versioning step is switched off. Saving a threshold only stores the working copy and records who changed it and when; no version is created and nothing in force changes.
- Detection, the detection snapshot and the return evaluation function use **only published versions** (whole version, never a mix with the working copy). A threshold that has never been published is not used at all.
- The metric key and return configuration of a threshold that has been published can no longer be edited (that would silently re-point its history); create a new threshold instead.

### Publishing
- A version is created only by Publish, with an effective date of today or later, counted in the regulator time zone setting from Fix 3. A past date is refused. The date also cannot be earlier than the start of the latest published version.
- The previous version ends the day before the new one starts; versions never overlap again.
- Publish is refused when there is nothing unpublished to publish.
- **The person who last changed the threshold cannot publish it.** Another person with `prudential_supervision.manage_config` must. This applies to a Super Administrator as well (confirmed): no exemption.
- New thresholds start inactive and become active on first publication. The Active switch is removed from the dialog; Archive (which now also needs a second person, see "Changes made on approval") remains the way to switch a threshold off.

### Rollback and Restore (confirmed: both need a second person)
- Rollback no longer publishes. It loads the chosen version's values into the working copy as an unpublished change, recorded against the person who rolled back; a different person must publish it, with an effective date of today or later.
- Restore no longer re-activates or re-opens the old version. The threshold stays inactive, marked as restored by that person, until a different person publishes it; publication starts a new version from the chosen date, so the archived gap is never re-judged.
- Rollback and Restore buttons become `GuardedButton` on `prudential_supervision.manage_config`, and their messages say that publication by another person is still needed.

### Save rules
- Optional values can be cleared: warning, breach, upper value, unit, end date, sector and return type. Clearing the sector turns a sector threshold back into a global one (this too takes effect only when published — versions will record the sector from now on).
- Comparator checks: at least one of warning or breach is required; "between" needs a lower and an upper value with lower below upper; for "at least" the breach value cannot be above the warning value; for "at most" it cannot be below it.

### Direct writes refused
- The two "write" rules are removed and a guard refuses any insert, update or delete on thresholds and versions that does not come from the governed routines, for every caller except the trusted backend. Reads are unchanged.
- Delete through the routine stays audited and works only for a threshold that was never published; a published one must be archived, so the history breaches were judged against is kept.

### Thresholds page
- Note under the heading: "Changes take effect only when published, by a different person from the one who made them. New thresholds stay inactive until published."
- Publish asks for the effective date (default today, earlier dates not selectable) and shows the server's refusal in plain words.
- Status shows Not published / Active / Active – unpublished changes / Archived, with who last changed it.
- Add, Save and Publish become `GuardedButton` on `prudential_supervision.manage_config`, the permission the server checks.

## Not included (listed as follow-ups in the review note)
- A Sector field in the dialog: the screen has none today, so "sector back to global" is proven by server checks only.
- Thresholds that have no version at all (older than versioning): they keep working as today; Section 0 lists them, and editing one is refused until its current values are published once.

## Tests
- Your test in the browser: user A edits and tries to publish (refused); user B publishes with today's date (works); a past date is refused. Uses the existing test personas; no new accounts.
- Rolled-back server checks: an edit creates no version and does not change detection for past or current periods; a new threshold is inactive and ignored until published; clearing each optional value; each comparator rule; future-dated publish leaves today's judgement unchanged; direct insert/update/delete on both tables refused; delete of a published threshold refused, of an unpublished one audited. Rollback and Restore create no version and change nothing in force; the person who rolled back or restored is refused at publish, another person succeeds.
- Unit tests for the status wording, date rule and refusal messages; typecheck and the full unit run compared with the baseline of 9 failures in 3 files.

## Order
Fix 8's verification and evidence files are completed first, then Fix 9 is built (see "Changes made on approval").
