# Production installation candidate

This is **not a commissioned production release**. Use `candidate/`, not the original `config/` exports, for review and rehearsal. The original exports remain the input history; they contained optional active regulators, legacy-sector carryovers and test form content and must not be installed directly.

## Reproduce the candidate

Install the Python `pglast` package and run `python3 production/tools/build_candidate.py`. This reads already-saved configuration and schema files only, writes a checksum manifest and explicit exclusions, and does not connect to development. It never imports institution, application, payment, authentication or file records. Review `candidate/excluded.json` against approved configuration before accepting any omission. Optional regulators remain inactive and are not part of the default installation.

Original migration history remains in version control. The schema snapshot already contains every
migration from 0418 onwards, because it was dumped from a database that has them all applied, so the
candidate does not replay them: doing so duplicates work and trips the migrations' own
"is this the old definition?" guards. Their files stay in `drizzle/migrations` as the record of how
the structure came about and as the way an older database is brought forward. Two parts a
public-schema dump cannot carry are generated separately and are part of the installation:
`install/05-storage-01.sql` (the 14 file storage buckets with their 51 access rules) and
`install/06-sign-up-trigger-01.sql` (the trigger that gives a new sign-in its application record).
Do not replay historical data-inserting migrations blindly.

Refresh the installation files after any database change:
`pg_dump --schema-only --schema=public --no-owner -f /tmp/schema.sql`, then
`python3 production/tools/build_schema.py /tmp/schema.sql production/install`, then
`python3 production/tools/build_storage.py`, then `python3 production/tools/build_candidate.py`.

## Disposable SQL rehearsal

Use a private PostgreSQL 17 instance, with the standard platform roles created in that private cluster. Set `PGHOST` to its `/tmp/` Unix socket, `PGPORT` to its private port, `PGUSER` to its local administrator, and `PGDATABASE` to a new `olras_rehearsal_...` name. Run `python3 production/tools/rehearse.py`. The runner refuses a Cloud host, verifies checksums, creates a new database, installs in one transaction, validates foreign keys and checks empty business/account/credential queues, FSRA-only activation and disabled workers/delivery. Logs go to `/tmp`.

`rehearsal_platform.sql` is a **local test double only**: never install it into Lovable Cloud or a genuine production database. Its outgoing-call function raises an exception. A passing SQL rehearsal does not prove hosted authentication, storage, worker authorization or production-scale performance.

## Managed production prerequisites and commissioning

Commission a separate Lovable Cloud environment only after development and security gates pass. Verify platform schemas, extensions, roles, Auth and Storage capabilities, private buckets and storage access policies against the application; `install/05-storage-01.sql` supplies the buckets and their rules, but the platform's own storage service, Auth and realtime integration still have to be checked on the hosted environment. Install reviewed schema/configuration under administrator supervision while no app functions are deployed, no cron workers are active, no provider secrets are configured and no payment integration is enabled. Perform the same post-install checks and independent platform review.

Provision secrets through Project Settings → Secrets, never through SQL, archives or source. Preserve the password-sealing key operationally: loss makes sealed credentials unusable. Configure application URLs, recovery redirects, email sender, private storage and worker endpoint for the **new** environment; never copy development endpoints or secrets. Authentication endpoint enforcement, recovery-session authorization and independently assessed recovery must pass before accepting accounts. Emergency administrator recovery stays disabled until separately configured and checked.

After approved master data and all gates are verified, an authorized administrator commissions selected notifications, workers and payment providers one at a time, verifying recipients, idempotency and business outcomes. Held development notices are not transferred or released. PayPal remains off until its required checks pass. No tool here publishes or deploys the app.

## Controlled business-record transfer

There is no automatic business-record migration. Obtain an owner-approved record allow-list and transfer purpose, define dependency closure, exclude QA identities and all simulated records, rehearse the selected transfer in an isolated environment, reconcile counts and financial/history references, review access rights and obtain explicit transfer authorization. Files require their own authorized private-storage transfer and checksum verification. Do not read, include or change `database_export_08_12_26`.

## Outstanding acceptance gates

- Independent configuration-content review and approval of every required omission/remap.
- Platform-owned storage service, Auth and realtime integration checked on the hosted environment.
- Representative account/recovery/worker tests on the hosted environment.
- Repeatable isolated concurrent-user tests, current scans and successful CI.

## Rehearsal evidence, 26 December 2026

Installed on an empty private PostgreSQL 17 database in one transaction, both times passing every
assertion in `tools/verify_install.sql`:

- Saint Lucia FSRA alone (`base`, `fsra`) — database `olras_rehearsal_pkg_1798285461`.
- All four optional regulator packages (`base`, `fsra`, `acb`, `ibr`, `abc_prudential`,
  `fsc_conduct`) — database `olras_rehearsal_opt_1798285475`.

Structure comparison against the release database (`tools/compare_schema.py`): 849 tables,
11,668 columns, 3,030 functions, 3,476 constraints, 2,106 indexes, 1,068 triggers, 1,789 policies
and every table/function right installed, with **0 unexplained differences**. The two accepted
differences are recorded in `tools/schema_differences_accepted.json`.

This proves the SQL installation only. Hosted authentication, storage service, worker authorization
and production-scale performance remain unverified.

## Concurrent-user measurement, 26 December 2026

`evidence/concurrent-lists-five-users.json` records three rounds of five simultaneous sessions
against a production-size synthetic population (1,000 institutions, 4,000 applications) on the
isolated rehearsal database. Worst case 185.97 ms, mean 176–184 ms per round, and every session
read exactly its own 800 rows and none of anyone else's.

## Post-snapshot release corrections, 26 December 2026

`install/07-release-corrections-01.sql` explicitly applies corrections 0428–0433 after the saved
schema snapshot. It contains no business/test inserts. Development-only staging correction 0434
is intentionally excluded: production must enforce required password change across records,
files and service calls, with the matching sign-in and password-completion service code.
Do not activate that stronger rule on the existing published environment before its services
are updated and checked. No services are automatically deployed by this package.

The shared development database retains published compatibility, so its two password-gate
definitions intentionally differ from this stricter candidate. This is a disclosed rollout
dependency, not a claim that the authentication finding is closed.

This measures the list queries and their access rules only. It is not hosted sign-in, browser
rendering, or the 20-session target in the certification workbook, which still needs an approved
isolated environment.