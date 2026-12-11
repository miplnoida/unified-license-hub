# Decisions

## Issuer rule (answered)

- The person who issued an action cannot complete or waive it; another officer must. Super Administrator excepted, as today.
- The issuer may cancel their own action, with a reason, only while the institution has neither responded nor submitted evidence. "Responded or submitted evidence" means: a response from the institution exists on the action, or a remediation evidence document has been stored against the action (including one uploaded for a response that was not finally submitted).
- Once either exists, cancelling by the issuer is refused with "The institution has already responded; another officer must cancel this action".
- Every cancellation keeps its reason in the action history and the audit record (who, when, reason), as closures do today.
- In `prudential_action_close_check`: `ISSUER_CANNOT_CLOSE` for kind `completed` or `waived` when actor = issuer; for kind `cancelled` when actor = issuer and a response or evidence document exists. Accepting a response (which completes the action) falls under "completed".
- Checks added to `verify-fix07.sql`: issuer cancels before any response (allowed, audited); issuer cancels after a response (refused); issuer cancels after an evidence document only (refused); another officer cancels after a response (allowed).

## Earlier stress events (answered)

- An event counts as acknowledged only when a supervisor's acknowledgement (person and time) is recorded. The old yes/no flag alone no longer counts.
- Events the old automatic step marked show as not acknowledged, with the Acknowledge button and the note "Marked automatically by the previous system; no supervisor review recorded."
- Stored records are not changed: no backfill, the old flag stays as it is.
- When a supervisor acknowledges one, it shows their name and the time, exactly like a new event, and the note disappears.
- The routine refuses a repeat only when a supervisor acknowledgement is already recorded, so the old flag never blocks the button.
- Check added to `verify-fix07.sql`: an event with the old flag set and no supervisor record can be acknowledged once, then is refused.
- Section 0 (read-only, for you to run against your app before accepting): how many events carry the old flag with no supervisor record.
