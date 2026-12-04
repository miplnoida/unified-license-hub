# EV-E4-35 - final security closure, 4 Dec 2026 (stopped early at the owner's request)

## Applied
- 0079 P12: examinations/findings read by supervision domain. Impact probe (rolled back) over all staff: every AML/CFT view holder keeps all 15 AML/CFT examinations; nobody loses a prudential record; 3 accounts without AML/CFT view (licensing_officer, prudential_analyst, qa-e4-officer) lose the 15 AML/CFT examinations. In-change self-test passed.
- 0080 P11: complaint tracking by access code only; code request to the address on file (existing code valid until the replacement is used); signed-in confirmed-address match; 5 wrong codes pause 30 minutes. In-change tests T1-T6 passed and rolled back. Live signed-out: reference + email -> {"found":false}; request for unknown reference -> {"ok":true}.
- 0081: prudential thresholds readable by staff or by a reader of a return on that configuration.
- Dialog markup: record text escaped in 9 confirmation dialogs (4 Critical + 2 Warning scan findings); test `src/test/security/dialogHtmlEscaping.test.ts`.
- Registration codes: uniform send answer when limited, one refusal wording on verify, status look-up limited to the last 24 hours, registration requires a registration-purpose check from the last 24 hours. Deployed. Session binding of the code NOT done.
- Credentials: account-creation and password-reset emails carry a one-time set-password link instead of a password; reset page clears the must-change requirement.
- Regression fix: address-approval panel action marker and lint overage.

## W-DYN authorization probe (rolled back, nothing saved)
Ordinary account: config_save/config_retire/config_delete on a governed table -> not_authorised; rdm_* -> Not authorised; rule_inventory_search -> forbidden.
Any caller incl. Super Administrator: user_roles, profiles, sec_user_roles and a table name carrying extra commands -> config_table_not_governed / Unknown regulatory metadata table. sectors rows before/after 24/24.

## Scan read at 08:37 UTC (taken before 0079; marked incomplete)
Code 8 Critical / 62 Warning; database 0 Critical / 34 Warning / 29 info; dependencies and connectors clear. Raw: deep-scan-0826-pre-0079.md.

## Not done
S7 reader switch (map of all 58 readers verified, no screen switched, read rule unchanged); downloads without shareable links; registration code session binding; notification-recipient live test; second deep scan; full regression after these changes; signed-in browser verification; item E deployment (waits on assignments).
