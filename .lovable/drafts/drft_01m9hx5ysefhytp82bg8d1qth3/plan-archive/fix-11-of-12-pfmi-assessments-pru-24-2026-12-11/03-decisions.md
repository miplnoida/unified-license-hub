# Decisions

## Different officer (answered)

The officer who approves or returns must be different from everyone involved in the assessment:

- the person who started it (`started_by`);
- the person who submitted it for approval (`submitted_by`);
- anyone who rated a principle: the last rater stored on each principle (`assessed_by`) and earlier raters taken from the audit entries `pfmi_principle_saved` for that assessment.

Refusal code `SAME_PERSON`, with a plain message on screen. No Super Administrator exemption. The rule is checked again at each approve or return, so someone who rates after a return is barred from the next approval. Verification first confirms that the audit entry stores the saving officer; if it does not, earlier raters are listed as a follow-up and only the stored raters are enforced.

The screen hides nothing extra for this rule (the server decides); a barred officer who clicks Approve or Return sees the refusal message.

## Action due date (answered)

- Default due date of each action opened on approval: 30 days after the approval date for a not observed principle, 90 days for a partly observed one. The approval date is today's date in the regulator time zone setting from Fix 3 (`returns_local_today()`), not the database date.
- Overdue reminders need nothing new: the Fix 7 reminder stages (days 1, 7, 14, 30) already run from each action's due date, in the same time zone.
- Changing the due date afterwards uses the existing routine `prudential_action_update`. What I found there: today it changes a due date with no reason and accepts a past date. This fix adds two refusals to that routine, for a change of due date only: a reason of at least 10 characters is required (it is already written to the audit entry), and the new date cannot be before today in the regulator time zone.
- Scope note: `prudential_action_update` serves every supervisory action, so these two refusals apply to all actions, not only the ones opened from PFMI. Nothing else in the routine changes (closing, status and other fields behave as today). In the screens I checked I found no control that changes a supervisory action's due date; before building I search all of `src/` for one and, if any exists, give it a reason box so it does not break.
- No new "change due date" control is added to a screen in this fix; it is listed as a follow-up.
