# Final approval package v14 (4 Dec 2026) — nothing here is applied

Each item can be approved on its own. Every item removes access that real people have today, which is why it was not applied with the rest. Exact statements are in `.lovable/reviews/e4-b2/sql/v14/`.

| Item | What it does | Who is affected today (read live 4 Dec) | Exact text | Tests on approval | Rollback |
|---|---|---|---|---|---|
| E | Licence and institution actions limited to the officer's regulator scope (all-regulators rule in the shared scope routines) | 47 active staff (51 in total) who are not Super Administrators have no regulator on their account and would be refused until a person assigns one. Regulators are not assigned automatically, by your instruction | `item-e-all-regulators-shared-scope.PREPARED-NOT-APPLIED.sql` | in-scope officer allowed, out-of-scope officer refused, Super Administrator unchanged, Apex and Primary User records untouched | saved `sql/v11/*.before.sql` texts |
| P11 | Signed-out complaint tracking by access code only (reference + email no longer enough) | 18 of 27 complaints have no access code; their complainants could track only after signing in or being issued a code | `P11a-public-tracking-needs-access-code.PREPARED-NOT-APPLIED.sql` | code accepted; reference + email refused; wrong reference gives the same answer as a wrong code | re-create the routine with the email path |
| P12 | Examination and finding records readable only with the view permission of the record's supervision domain | Staff with only prudential or inspection permissions stop seeing the 15 AML/CFT examinations; needs your release from the AML/CFT freeze and confirmation of the permission mapping in the file | `P12-examination-domain-read.PREPARED-NOT-APPLIED.sql` | prudential-only officer: prudential read, AML/CFT refused; AML officer: AML/CFT read; institution user still sees an issued report | re-create both read rules as before |
| S7 | Other people's profile details readable only through record-checked name look-ups | 58 screen readers must be switched first (`s7-final.md`); until each is switched and browser-checked, narrowing the rule would blank names on staff screens | not written: needs the screen-by-screen switch, then one rule change | each switched screen checked in the browser as staff and as institution user | restore the staff read rule |

## Decisions still needed (features, not approvals)

| Feature | What is open | Why it was not changed today |
|---|---|---|
| Registration codes | Tie the code to the requesting browser session; stop revealing whether an address is registered, verified or limited | Changes the public sign-up flow that certification cases already passed; needs its own browser test round with a QA mailbox |
| Credential delivery | One-time set-password link instead of a temporary password | Changes the account-creation and forced-password journey (T07 cases passed on the current flow); needs a QA browser session |
| File access | Serve files through the checked function instead of five-minute links | Touches every download in the app; needs browser download checks per module |
| Prudential thresholds | Readable by any signed-in account | Read by the return validation panel; whether institution users see that panel must be confirmed in the browser first |
| Workflow notice wording | Staff acting on a step can edit the wording sent to the applicant | Accepted staff capability or removal — your choice |
