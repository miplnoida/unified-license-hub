# EV-E4-25: institution portal access boundary (2 Dec 2026, 14:43-14:46 UTC)

Account: qa-e3-primary@qa.olras.invalid (Primary User, QA-E3 Registration Applicant Ltd). Local preview, shared Cloud.
Cases: T07-07-A, T07-07-B, T07-07-C; T19-04-B.

- `boundary.py`, `out.txt`: script and output. `screenshots/`, `aria/`: one capture per page (first session).
- Screen: own licence and own thread open; another institution's licence ("License not found"), thread ("You do not have access to this correspondence"), return filing ("Filing not found or not visible to you") and 8 staff pages ("Access Denied") are refused. Same result after reload and in a second, independent sign-in.
- Server, as this user (read-only and same-value refusal checks only): licences 1 (own), institutions 1 (own), threads 2 (own), accounts 1 (own), memberships 1 (own), other licence/thread/filing by id 0 rows, activity log 0 rows, security events 0 rows; same-value write to own institution name changed 0 rows; write to own licence refused (403); staff user-list and create-user services 403.
- 16 "access denied" security events recorded for the 8 staff pages across the two sessions (read back from the database and seen on the Security Events page as QA administrator, EV-E4-28).
- Not exercised: refusal of ended, expired or future-dated access (held under S16).
