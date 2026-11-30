# E2 continuation — execution order

Approving this starts execution straight away. Every item is already approved. No new decisions are needed.

## 1. Sign-in and QA account security
- Ask for the temporary test sign-in (normal authentication, no security bypass).
- Rotate the passwords of the four QA staff accounts. Set them directly, without emails, reset links or codes, and do not reuse yopmail credentials.
- Revoke the existing sessions of the four QA accounts.
- Remove the legacy admin role from the QA approver, keeping only its workflow role.

## 2. Check that QA emails are blocked
- Run one controlled QA action that would normally send an alert.
- Confirm all of the following:
  - no external email was sent;
  - the QA in-app notice was delivered;
  - the notice to real administrators was blocked;
  - business notification settings are unchanged (checked before and after).
- Trace the 9 extra emails in the existing logs: what triggered them, event type, recipients, and whether passwords, codes or links were exposed.
- Trigger no password resets.

## 3. Approved changes, in parallel with the above
- Apply G01, G08/G09/G10, G12, D1, D3 and the narrow public-register access.
- Use the exact approved changes. Before each one, check that the live definitions match its rollback script.
- Preserve existing records, RLS and access scopes.
- Add a focused test for each rule (D1 discount and exemption order, D3 rule toggle).

## 4. Functional testing (after steps 1–2 pass)
1. Retest Communications, the Entity 360 timeline and Fit & Proper positions.
2. Check form preview validation in the browser.
3. On the isolated QA workflows, test publishing, versioning, routing and maker-checker approval.
4. Run the remaining module journeys, and move to unaffected modules whenever one is blocked.
5. Check server-side permissions with each distinct QA role.

## 5. Report
- Features passed out of 123.
- Test cases passed, failed, blocked and remaining out of 369.
- Journeys completed out of 26.
- Status of each module.
- Fixes applied and retested.
- External emails sent.
- Remaining blockers.

Unchanged: D2, SEC-01 A/B/C and the AML-CLOSE-08 freeze. No publishing and no unapproved database changes.
