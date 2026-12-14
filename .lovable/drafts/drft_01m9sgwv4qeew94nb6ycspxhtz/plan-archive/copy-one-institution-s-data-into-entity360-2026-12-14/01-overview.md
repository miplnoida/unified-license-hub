# Copy one institution’s data into Entity360

## Scope

Prepare this draft for testing with a limited snapshot of **DEMO AML 06 Rodney Bay Payments Ltd**. The institution was found in your app. You authorised retaining real personal names, emails and related content for this request.

This is not a full database copy. Your app remains unchanged. The copied records are a snapshot and will not stay synchronised with your app. Accepting the draft does not transfer its data into your app.

## Implementation order

1. Inspect the selected institution’s dependencies and the records consumed by Entity 360 and the permission-checked Web Users service. Check actual associated-user records before promising Primary or Secondary User coverage.
2. Prepare a minimal data inventory covering institution identity, licence and taxonomy references, addresses and associated portal-user profiles and memberships needed for this test. Include other non-protected Entity 360 information only where necessary and safe. Report omitted sections rather than filling them with invented history.
3. Copy only this inventory into the draft, preserving real profile information and existing Primary/Secondary relationships. Keep distinct people distinct. Do not copy real authentication accounts, password hashes, identities, sessions, tokens, secrets or private storage credentials. Resolve account-linked dependencies using draft-only invented authentication identities, without enabling sign-in as real people or emailing them.
4. Keep the existing draft administrator for browser verification. Do not alter production roles, application permissions, security rules, approval states or business records. Leave all AML/CFT, FSRA and STR records and holds untouched. Do not activate schedulers, replay notifications, send email, make payments or publish.
5. Open the actual institution in this draft. Check its Entity 360 navigation at the reported window size and at 1280×1800, then verify the Web Users list against the copied associated-user records. Check Primary and Secondary labels where those associations exist. Reload and confirm the data remains available. Do not create users, replace the Primary User or change memberships as part of verification.
6. Report the data copied, sections excluded, associated-user coverage, browser results and any unavailable services or attachments. Do not claim coverage for sections or user types absent from the source.

## Technical details and safeguards

- Source institution: `public.licensees.id = aa220000-0000-4000-8000-000000000006`.
- Read the source through the production read-only query interface; never use a full database dump.
- `WebUsersTab` calls `loadEntityWebUsers`, which invokes `list-web-users`; verify the service’s actual dependency and authorization requirements before preparing inserts.
- Inspect foreign keys, relevant triggers and notification side effects before any draft import. Prepare exact scoped statements and a draft-only rollback strategy; if safe import cannot be achieved without changing security or triggering external effects, stop and report the blocker.
- Treat this as a limited real-record import, not reusable fabricated example data. Keep real business records and personal data out of the committed, automatically replayed `db/seed.sql`, whose folder rules require sanitised data. Use a private temporary import outside project files for the real snapshot, applied only to this draft after approval. Do not commit real personal records into source files.
- Keep reusable example data sanitised. Any new reusable invented authentication fixtures must follow the existing `db/seed.sql` rules and preserve separate user identities.
- No changes to how data is structured are planned. If dependencies require such changes, report that before expanding scope.
- Imported database references do not guarantee file availability. Do not copy private file contents or bypass storage checks; report any attachment that cannot be opened.

## Acceptance criteria

- The selected real institution opens in this draft without mocked institution responses.
- The Web Users section shows the selected institution’s actual copied associations through the existing authorized service, or clearly reports a verified limitation.
- Navigation is checked in the browser with real draft data, including the last accessible section and Web Users.
- No data or security changes occur in your app; protected records, holds and external services remain untouched.
- Real authentication material and personal source data are not committed to the project.
