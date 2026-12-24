# Final approval on by default for post-licence requests (24 Dec 2026, owner request 07:40 UTC)
- 0325: QA-B1-only limit removed; approved variation written to the licence's Variations list; unmapped service = renewal or variation by default; Fit & Proper follows the service's own setting.
- 0326: a request whose service has no fee can be submitted (the screen kept Submit off) and approved; renewals still need a fee set up. Review finding fixed: a service named after a register (address, directors, ownership, branch...) or ending a licence is refused until bound, never a plain variation.
- Data: 10 Credit Union services bound to their register; Property Developer Variation bound; Approve enabled at level 2 of both Property Developer workflows and published; Variation form v1.1 without the "switched off" wording (drafts already started keep v1.0 wording).
- On screen (QA-B1, LIC-2026-000175, APP-2026-002075): submitted by the Primary User, approved by Licensing Officer then Licensing Supervisor, change shown under Variations after reload, company sees Approved after a new sign-in, direct licence edit refused (403), no new licence.
- Rehearsed and rolled back: APP-2026-002074 (variation) and APP-2026-002073 (renewal, expiry 2027-12-17 -> 2028-12-16).
- Not shown: the approved wording is not on the public register (staff-only Variations list).
## Undo
Run the five *.before.sql files plus payment_nothing_payable.before.sql; re-create the limit from drizzle/migrations/0324. QA-B1 Licence Variation service can be retired in Master Configuration.
