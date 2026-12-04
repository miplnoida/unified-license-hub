# Signed-in verification checklist for the QA analyst (4 Dec 2026)

This replaces `qa-analyst-checklist.md`. Every step is done by a person in the normal screens of the preview. Record Pass / Fail and a screenshot per step. Use only QA accounts and QA records (QA-B1, QA-E3, QA complaints). Never use a genuine account, never switch the second sign-in check on for a genuine account, and do not send anything to a real mailbox.

Sections marked (today) test changes being delivered on 4 Dec; run them once the report for that item says "applied".

## 0. Before starting
| Need | Who provides |
|---|---|
| qa-e4-admin signed in | QA analyst |
| QA Officer, QA Approver, QA Analyst, QA Supervisor: password reset and QA-B1 regulator assigned | A Super Administrator, in the staff screens |
| qa-e3-primary signed in | Owner holds the password |
| qa-s12-probe-1 (ordinary account) signed in | Owner holds the password |
| One QA account chosen for the second sign-in test | Owner |
| A QA applicant with one draft and one submitted application on QA-B1 | Existing QA records |
| QA mailbox capture on for QA addresses only | Super Administrator |

## 1. Regression of everyday journeys (any staff account)
1. Sign in; Dashboard, Applications, Complaints, Notifications and Help > User Manual load.
2. Open an application: submitted form answers are visible in the Forms section.
3. Download one document from an application and one from a complaint: the file opens.
4. Run one report preview and one export: both complete.

## 2. Second sign-in check (controlled QA account only)
1. Super Administrator switches the check on for the chosen QA account.
2. Sign in with the password: only the code step appears.
3. Without entering the code, open /applications, /complaints and /admin/web-users directly: the code step stays and no data shows.
4. Enter the captured code: the account loads normally.
5. Sign out and sign in again: the code is asked again. An old code is refused.
6. Repeat steps 2 to 5 with qa-e4-admin (administrator): identical result.
7. Switch the check off for both accounts.

## 3. Licensing lifecycle (DEF-E4-68 to 75)
1. Applicant, draft application: every form is editable; pay; submit once. A second submit is refused.
2. After submission the forms are read-only for the applicant.
3. Officer raises an information request: the applicant can edit and answer it; after the answer the forms lock again.
4. Officer returns for correction: applicant edits and resubmits; locked afterwards.
5. Approver opens final approval: the prerequisites panel lists each form with its state; failed items expand to show missing fields and a link.
6. Approver approves an application that an officer filed for someone else: allowed. The applicant, or the officer who filed it, tries to approve: refused.
7. Officer changes classification on a QA application and back: the submitted answers remain visible to staff.

## 4. Institution users (qa-e3-primary)
1. My Institution shows the institution profile and no supervisory ratings or notes.
2. Web users: the list shows the institution's users only.
3. Add a second Primary User: refused. Submit and withdraw an access request with a letter attached.
4. Help > User Manual: no internal-only chapters.

## 5. Staff administration (qa-e4-admin)
1. Licensee Web Users lists only institutions within the account's regulators.
2. Delete a QA web user with no activity: removed; one with records: refused with a reason.
3. Try to grant yourself a role: refused.
4. Settings > Integrations: change a connection's address to a different host: it is held as "awaiting approval" and the proposer cannot approve it. A second Super Administrator approves it.

## 6. Complaints
1. Officer with triage and the complaint's regulator: confirm or dismiss one QA duplicate pair: succeeds. View-only account: refused.
2. Staff view of CMP-2026-000135 shows the filed details (T15-01-C).
3. (today) Signed-out tracking page: reference + access code opens the complaint. Reference + email alone does not; the page offers "Send me an access code". Requesting a code for a QA complaint shows the same confirmation whether or not the reference exists. The captured code then opens the complaint. A wrong code five times in a row is refused for a period.
4. Signed-in complainant opens their own complaint without a code.

## 7. Examinations by supervision domain (today, security only)
1. Officer with prudential or inspection view only: prudential examinations and findings open; AML/CFT examinations are absent from lists and refused by direct address.
2. Officer with AML/CFT view: AML/CFT examinations open exactly as before. Do not create, edit or progress any AML/CFT record.
3. Institution user: an issued examination report for their own institution still opens.

## 8. Names on screens (today, after each batch is reported switched)
For each screen, confirm people's names still appear where they did before: application workflow panel and decision summary, approver view, change history and return history drawers, complaint investigation tab and assignment picker, fit-and-proper determinations, return workflow panel, acting-on-behalf banner, institution Primary User card and Web Users tab, staff list, notifications. As qa-s12-probe-1, no other person's email or profile is shown anywhere.

## 9. Registration, password setup and downloads (today)
1. Public registration with a QA address: request a code, enter it, complete the four steps and submit: success page appears.
2. Enter a code requested in another browser: refused. Request a code for an address that is already registered: same message as for a new address.
3. Create a QA web user: no temporary password is shown or sent; the captured set-password link opens once, sets a password and signs in; opening it again is refused.
4. Download a file as a permitted user: opens. Copy the download address into a signed-out window: refused.

## 10. Negative checks with an ordinary account (qa-s12-probe-1)
Opening /admin, /settings, another institution's page, another person's application or complaint by address: each shows the access notice and no data.

## Reporting back
Send the step numbers with Pass / Fail. A Fail needs the account used, the address bar and a screenshot.

## Addendum - 4 Dec 2026, 10:00 UTC (changes 0082-0083 and download/notice/registration updates)

Run in the preview, not the published site. Record PASS only with a screenshot or saved file.

| # | Sign in as | Steps | Expected |
|---|---|---|---|
| A1 | Applicant with an uploaded document | Open the document from the application | Opens or downloads; address bar shows a local address (starts with "blob:"), not a storage link |
| A2 | Staff, then have access removed (role or assignment) while the page stays open | Click the same document again | Refused with an error message; nothing opens |
| A3 | Staff with audit export permission | Download a completed export | A CSV file is saved |
| A4 | Licence holder | Download the licence certificate | PDF is saved |
| A5 | Applicant | Open the submission acknowledgement | PDF opens |
| A6 | Anyone | Upload an .html or .svg file as a supporting document, then open it | It downloads; it is never displayed in the browser |
| A7 | Correspondence participant | Open an attachment | Opens |
| A8 | Support requester and support staff | Open a ticket attachment | Opens |
| N1 | Officer acting on an application step that sends a notice | In the preview, change subject and body, confirm | Notice in the queue carries the edited plain text; recipients are those configured for the step |
| N2 | Same officer | Paste `<script>alert(1)</script>` and a line break in the subject | Stored subject is one line; body has no tags |
| R1 | New visitor, browser 1 | Request and enter a registration code, continue | Verified; registration can be submitted |
| R2 | Browser 2 (different browser or private window), same address, within 24 hours | Skip the code and try to submit a registration for that address | Refused: "Email verification is required" |
| R3 | Browser 2 | Enter the code that was sent to browser 1's request | Refused with the generic code message; browser 1 can still use its remaining attempts |
| S1 | Staff | Application detail, complaint list, audit log, return history, document store, committee pages | Officer and applicant names show as before (no "Unknown user" where a name showed previously) |
| S2 | Applicant | Own application | Own name shows; no other person's details |
| F1 | One QA account with the sign-in code switched on by the owner | Sign in with password only, then try any page | Held at the code step; after entering the code everything opens; after sign-out and password-only sign-in it is held again |
| M1 | Staff without notification settings permission, using the browser's developer tools is NOT required | Perform a normal workflow action | Only the configured recipients appear in the notification queue |
