# EV-E4-28: administrator view of the institution user's trail (2 Dec 2026, 14:55 UTC)

Account: qa-e4-admin@qa.olras.invalid (Security Administrator), read-only.
Cases: T19-04-B, T19-04-C, T07-07-C.

- Activity Logs, search "profile_updated": the Primary User's change of 14:48:58 is listed (actor shown as an account id, not a name: DEF-E4-32).
- Security Events: the Primary User's refused staff pages (/admin/web-users, /admin/fees and others) are listed as ACCESS DENIED with time and account.
- Setup pages opened read-only: Services master opens (no rows shown to this account); forms, return types, configurations, schedule and validations are "Access Denied" for this account.
