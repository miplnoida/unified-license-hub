# Entity360 limited institution snapshot

## Result

Copied the selected institution's identity, party and organisation into this draft only. No application code, permissions or data structure changed. The real snapshot is not included in reusable example data or committed import files.

Source institution: DEMO AML 06 Rodney Bay Payments Ltd, `aa220000-0000-4000-8000-000000000006`. Source party: `aa110000-0000-4000-8000-000000000006`.

## Source inventory and limitations

Production read-only queries confirmed:
- One institution, its party and organisation; existing draft sector, identity status and publication policy references were present.
- Zero directly linked profiles, zero memberships, zero legacy access links, zero PPOC mappings and zero address usages for this institution/party.
- One licence with one institution-licence association.

Licence import was deliberately omitted: existing licence insertion triggers create supervisory plans/actions, original terms and reporting obligations, and licence associations derive reporting obligations. Copying them would create new business history rather than a faithful limited snapshot. No trigger, gate, security rule or lifecycle status was bypassed. AML/CFT, FSRA and STR assessment/history data, all other supervisory/business sections, files, notifications, payments and authentication records were not imported. The draft's empty sections do not represent the source institution's complete history.

The approved inventory found no personal portal-user profiles to copy; no invented Primary or Secondary User was added. The prior mocked-user browser check is not evidence of real associated users.

## Data writes and reversibility

A single scoped data-change tool request inserted the party, which triggers the organisation projection, restored the copied organisation's source dates and labels, and inserted the institution with its original identity fields. Pre-write queries confirmed neither institution nor party existed in this draft. No source database write occurred. Follow-up queries confirmed one institution and one organisation, zero associated users and no licence association.

There were no relevant email/network triggers on these inserted identity rows. Licence triggers were inspected separately and led to exclusion. No external action was invoked.

If removal is later requested, use a new explicitly scoped draft-only transaction in dependency order: delete `licensees` where `id = aa220000-0000-4000-8000-000000000006`, then `organizations` where `party_id = aa110000-0000-4000-8000-000000000006`, then `parties` where `id = aa110000-0000-4000-8000-000000000006`. Recheck dependencies first if the user creates additional draft records. This rollback was not executed.

## Browser verification

Script: `/tmp/browser/e360-real/check_real.py`.

Signed in as the existing invented draft administrator, `demo@example.com`, with no intercepted or mocked data responses:
- At 1138×626, actual institution heading rendered; navigation scroll height 1108 versus visible height 451. Provenance and View as at a date both reachable.
- At 1280×1800, actual institution heading rendered; navigation fully visible and the same controls reachable.
- At each size, clicked Web Users and captured the actual `list-web-users` response: HTTP 200, `profiles: []`.
- Verified both “No web users linked to this entity.” and “No active Primary User assigned to this entity.”
- Reloaded at both sizes and repeated the real Web Users read successfully.
- No page or console errors. No account creation, assignment, membership changes, payment, publication or email actions.

Screenshots inspected: `/tmp/browser/e360-real/screenshots/1138x626-users.png` and `1280x1800-last.png`.

Primary/Secondary label coverage with real people is unavailable because the selected source institution has neither. Non-admin role coverage, licence details, attachments, historical date replay and other business sections were not verified.

The copy is a point-in-time snapshot and will not stay synchronised. It exists only in this draft; accepting does not transfer these rows to the app, and future drafts do not automatically receive this private import.
