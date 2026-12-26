# Manual testing guide book for the master certification

## What you will receive

1. **OLRAS Manual Testing Guide Book (Word).** All 369 cases from the current master certification (version 26), in the order a tester should run them.
2. **A sample files pack (ZIP).** The files the guide asks testers to upload: proof of payment, authorisation letter, CVs, financial statements and a return spreadsheet. It also holds files that must be refused, such as a wrong file type and an oversized file.

Testers record results in the existing master workbook, which already has "Manual check (OK / Not OK)" and "Manual check remarks" columns. All 369 rows are blank there today. No new tracker is needed.

## What each case will contain

| Part | Content |
|---|---|
| Case | Number, purpose, and whether it is positive, negative or persistence |
| Sign in as | The exact test login. Reviewer, approver and Finance are always separate people |
| Before you start | The record or earlier case it depends on |
| Steps | Menu path, screen name, button names, one action per step |
| Values to enter | A table with every field and the exact value to type or select |
| You should see | The expected message, status or record |
| If it differs | What to note and photograph |
| Result | OK / Not OK / Blocked, with remarks |

Example of a values table (fee payment, Module 08; field names will be checked against the screen):

| Field | Enter |
|---|---|
| Payment method | Bank transfer |
| Payment date | Today, as yyyy-mm-dd |
| Bank name | Bank of Saint Lucia |
| Reference | BSL-20261227-0418 |
| Proof of payment | `payment-advice-0418.pdf` from the sample pack |

Values will read like real filings, as you asked earlier. Numbers will add up, so balance sheets, ratios and risk scores come with the expected answer. References that must be unique will show how to change the last digits on a second run.

Cases that share a journey will be written as one run. For example, one application carries draft, payment, correction, approval and licence issue, so testers do not enter the same data repeatedly.

## What I found that affects testing

- **Most staff test logins cannot open the test records today.** Staff now see only the regulators they are responsible for. In the main app, only four test staff logins (Finance and reporting) are linked to the QA-B1 test regulator. Officer, supervisor, approver, inspector and complaints logins are not. Without a fix, many cases would fail for the wrong reason.
- **110 of the 364 passes were proved only in a separate test copy**, not in the main app. These matter most before release:

| Module | Cases to prove in main |
|---|---|
| 01 Configuration | 2 |
| 05 Fit & Proper | 13 |
| 10 Prudential | 20 |
| 11 AML/CFT | 24 |
| 12 Supervisory planning | 15 |
| 13 Examination | 11 |
| 14 Findings | 12 |
| 15 Complaints and enforcement | 13 |

- **Rohit's sign-in is now visible to me.** It was not at the last attempt, which is why Aarti's and Anisha's approved settings were never saved.

## Steps

1. **Prepare the test logins.** Using Rohit's session and the normal administration screens, give each staff test login responsibility for the QA-B1 test regulator, only in its own area of work. No role changes and no real employees. Every change is recorded and can be removed after testing.
2. **Prepare the starting records.** Check which test institutions, licences, forms and periods are usable for each module. Add what is missing through the normal screens, under QA-B1 only.
3. **Check the screens.** Open each screen the guide names, with the right login, and copy its real field names, choices and mandatory markers.
4. **Write the guide and the sample files**, module by module.
5. **Check the finished book.** All 369 case numbers present once, every login works, every sample file is accepted or refused as stated, and the pages read cleanly.
6. **Save Aarti's and Anisha's settings** exactly as you approved on 26 December, after confirming the session is still Rohit's. Then read them back.

My part should take roughly two to three hours of working time, including screen checks. You will have the complete book before Monday morning, with Monday's modules written first.

## Timeline to 31 December

The team is not available on Saturday 26 and Sunday 27 December, so testing runs on three working days. I prepare the logins, records and guide before Monday, so testers can start straight away. Nobody from your team is needed for that, but Rohit's session must stay available for steps 1, 2 and 6.

| Date | Work | Cases |
|---|---|---|
| Sat 26 – Sun 27 Dec | My preparation: logins, records, complete guide and sample files. No team work | – |
| Mon 28 Dec | Modules 01, 05, 10, 12, 13, 14 and 15. These include the cases not yet proved in the main app | 132 |
| Tue 29 Dec | Modules 02, 03, 04, 06, 07 and 08; retest Monday's fixes | 117 |
| Wed 30 Dec | Modules 09, 16, 17, 18 and 19; retest everything fixed by the end of the day | 92 |
| Thu 31 Dec | Release decision | – |

This covers 341 cases. The other 28 are on hold, as explained below.

At about 15 minutes per case, 341 cases are roughly 85 hours of testing. With only three days, plan for **at least five testers in parallel**. The 15 minutes is my assumption. With fewer testers, finish Monday's list first, because it carries the most risk. Failures should be reported the same day, as there is no spare day for late fixes.

AML/CFT adds 24 cases, about 6 more hours. If you want it tested, release it by the end of Tuesday so it fits on Wednesday.

## What the guide alone cannot close

- **AML/CFT (24 cases)** is under your freeze. I will write the steps but mark them "Do not run" until you release it.
- **Backup and recovery (3 cases)** need a separate database to restore into. Restoring over the live one is not safe.
- **20 people at once (1 case)** needs a safe environment, because the last repeat runs interrupted the live service.
- **Policy simulation (1 case)** has not been shown to work. The guide will tell testers exactly what to look for.
- **Decisions waiting on you:** Education & Training Fit & Proper, AI Investment fee and Fit & Proper, and Finance checking the XCD 50 payment on APP-2026-002033.
- **Ten automated checks still failed** in the last full run, two of them in the frozen AML area.

Release on 31 December depends on these as well as on the manual results. The recommendation today remains NO-GO.

## Limits

- Testers use the QA-B1 test regulator only. No real applications, institutions, emails or card charges.
- I will check screens and logins, but I will not run all 369 cases myself. The guide is not evidence of a pass.
- Passwords will not be printed in the guide. It will refer to the shared certification password you already hold.
- No app code, permissions, workflows, fees or existing forms are changed, and nothing is published.

## Technical details

- Source: `OLRAS_Master_Certification-E3_v26.xlsx`, sheet Test Cases (369 rows, 123 features, 19 modules). The generic B and C rows will be turned into specific steps from the recorded results, defect list and screen code.
- Staff access follows `application_within_responsibility_for` and `module_staff_regulators`: home regulator, active responsibility or role scope. No regulator role scopes exist, and only four QA accounts carry QA-B1 as home regulator.
- Responsibilities are added in Operating Structure → People & Responsibilities, using "Selected areas of work" for each login's own function.
- The accounts created for Modules 10–15 in the separate test copy must be replaced by the certification logins; I will confirm none are referenced.
- On approval, the guide and the preparation steps are added to `roadmap.md` as open tasks.
- Outputs go to Files as one collection. An internal list of every access grant and record created goes to `.lovable/reviews/manual-guide/`, with removal steps.
