## Decisions recorded

### Withdraw evidence (answered)

- A Preparer may withdraw evidence while the return is open for filing, under the same rule as attach (`returns_can_prepare_obligation`), but only evidence they uploaded themselves (`uploaded_by` is the caller).
- A user with the submit capability may withdraw any evidence on the open return.
- Withdrawal keeps the record and writes the audit entry as today (who, when, which document, reason).
- Once the return is submitted, nobody can withdraw evidence. Today returns staff with the upload-documents permission and Super Administrators can withdraw after submission; this fix removes that for them too, with the existing message "Submitted evidence is durable regulatory record and cannot be withdrawn".
- Screen: Withdraw shows only on an open version, to a user with submit, or to a Preparer on their own uploads.
- Verification adds: Preparer withdraws own upload; Preparer refused on another user's upload; submitter withdraws any; after submission the Preparer, submitter, returns staff and Super Administrator are all refused.

### Request kinds (answered)

- An institution may respond only to open requests of kind RFI or CORRECTION.
- COMMENT, AMENDMENT and EXTENSION requests are refused with a clear error ("This kind of request cannot be answered here"); amendment and extension requests keep their own decision routines.
- Screen: the response box appears only on open RFI and CORRECTION requests.
- Verification adds: a response to an open COMMENT, AMENDMENT and EXTENSION request is refused and the request is left unchanged.

### Overdue scope (answered)

- The rule "a filing with an accepted version is not overdue while an amendment is being prepared" applies to the returns screens, the overdue check and reminder, and the two supervisory dashboard counters.
- The two counters (`sup_dashboard_summary` returns → overdue, `sup_entity_supervisory_state` → filings_overdue) stop using their own calculation (`accepted_at is null and due date passed`) and count the server overdue flag of the filing queue (`v_return_filing_workflow_state.is_overdue`) at query time, inside the same permission blocks as today. Only these two expressions change in those routines.
- No stored report or widget definition is rewritten.
- If the count cannot be read, the routine returns it as null and the dashboard card and the institution's supervisory panel show "Unavailable" instead of 0; a failed load of the whole summary also shows unavailable, not zero.
- Effect to expect: the dashboard number will match the filing queue's Overdue count. It can differ from today's number, because today it also counts rejected filings and uses the original due date.
- Not included: periods that are past due with no filing opened are shown as overdue on the institution calendar but have never been part of the queue or dashboard counters; that stays as it is.
- Verification adds: for the same synthetic data the queue's Overdue count, the dashboard counter and the institution panel counter are equal, before and during an amendment; a forced read failure shows "Unavailable".
