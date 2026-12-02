# EV-E4-26: institution portal functions (2 Dec 2026, 14:48-14:54 UTC)

Account: qa-e3-primary@qa.olras.invalid. Local preview, shared Cloud. Only QA-E3 records and the user's own profile were changed, all through the normal screens.
Cases: T07-03-A/B/C, T07-05-A, T16-01-C, DEF-E4-31 retest; certificate download.

- `portal.py`; `out1.txt` (profile, notifications, licence certificate, returns), `out2.txt` (access request, correspondence), `out3.txt` (server refusals).
- Profile: phone and department saved, kept after reload; activity entry `profile_updated` 14:48:58.
- Notifications: "Mark all read" clears the unread count, stays cleared after reload, dashboard shows 0; activity entry `NOTIFICATIONS_BULK_MARKED_READ`.
- Licence: "Download Certificate" downloads `license-certificate-LIC-2026-000168.pdf`.
- Returns: obligations calendar and "New Return" open; both state that no return is configured for the licensed sector. Post-licence request page states no service is configured.
- Access request: screen refuses a request without letter, reason, role, name/email; request UAR-2026-7254A7BA (add user, Mr. Darnell Felix, qa-e3-secondary@qa.olras.invalid) submitted with letter, listed, kept after reload, withdrawn, withdrawn state kept after reload. Events SUBMITTED 14:50:07 and WITHDRAWN 14:50:12. No account was created; the request was never reviewed or decided.
- Server refusals as this user: empty letter 400, letter path outside own folder 400, unknown request type 400, review 403, decide 403, second withdrawal 403, another institution's profile 403.
- Correspondence COR-2026-000018: officer's unsent draft is no longer shown to the institution (DEF-E4-31); own draft saved, kept after reload, discarded; reply sent, shown after reload; list shows last activity 02 Dec 2026 and "Regulator" as waiting party. Two notices queued, both stamped QA origin (held, not sent).
- Not verified: the letter's signed link (new tab opened, address not captured).
