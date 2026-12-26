# Production installation candidate

This is **not a commissioned production release**. Use `candidate/`, not the original `config/` exports, for review and rehearsal. The original exports remain the input history; they contained optional active regulators, legacy-sector carryovers and test form content and must not be installed directly.

## Reproduce the candidate

Install the Python `pglast` package and run `python3 production/tools/build_candidate.py`. This reads already-saved configuration and schema files only, writes a checksum manifest and explicit exclusions, and does not connect to development. It never imports institution, application, payment, authentication or file records. Review `candidate/excluded.json` against approved configuration before accepting any omission. Optional regulators remain inactive and are not part of the default installation.

Original migration history remains in version control. The schema snapshot is supplemented by migrations 0418–0422, with the single development-only endpoint assignment omitted from the compiled installation. Do not replay historical data-inserting migrations blindly. A final schema comparison against the final release candidate is still required before commissioning.

## Disposable SQL rehearsal

Use a private PostgreSQL 17 instance, with the standard platform roles created in that private cluster. Set `PGHOST` to its `/tmp/` Unix socket, `PGPORT` to its private port, `PGUSER` to its local administrator, and `PGDATABASE` to a new `olras_rehearsal_...` name. Run `python3 production/tools/rehearse.py`. The runner refuses a Cloud host, verifies checksums, creates a new database, installs in one transaction, validates foreign keys and checks empty business/account/credential queues, FSRA-only activation and disabled workers/delivery. Logs go to `/tmp`.

`rehearsal_platform.sql` is a **local test double only**: never install it into Lovable Cloud or a genuine production database. Its outgoing-call function raises an exception. A passing SQL rehearsal does not prove hosted authentication, storage, worker authorization or production-scale performance.

## Managed production prerequisites and commissioning

Commission a separate Lovable Cloud environment only after development and security gates pass. Verify platform schemas, extensions, roles, Auth and Storage capabilities, private buckets and storage access policies against the application; the public-schema snapshot alone does not supply those integrations. Install reviewed schema/configuration under administrator supervision while no app functions are deployed, no cron workers are active, no provider secrets are configured and no payment integration is enabled. Perform the same post-install checks and independent platform review.

Provision secrets through Project Settings → Secrets, never through SQL, archives or source. Preserve the password-sealing key operationally: loss makes sealed credentials unusable. Configure application URLs, recovery redirects, email sender, private storage and worker endpoint for the **new** environment; never copy development endpoints or secrets. Authentication endpoint enforcement, recovery-session authorization and independently assessed recovery must pass before accepting accounts. Emergency administrator recovery stays disabled until separately configured and checked.

After approved master data and all gates are verified, an authorized administrator commissions selected notifications, workers and payment providers one at a time, verifying recipients, idempotency and business outcomes. Held development notices are not transferred or released. PayPal remains off until its required checks pass. No tool here publishes or deploys the app.

## Controlled business-record transfer

There is no automatic business-record migration. Obtain an owner-approved record allow-list and transfer purpose, define dependency closure, exclude QA identities and all simulated records, rehearse the selected transfer in an isolated environment, reconcile counts and financial/history references, review access rights and obtain explicit transfer authorization. Files require their own authorized private-storage transfer and checksum verification. Do not read, include or change `database_export_08_12_26`.

## Outstanding acceptance gates

- Independent configuration-content review and approval of every required omission/remap.
- Final schema/access-policy parity and platform-owned storage/realtime integration.
- Empty managed-platform installation and representative account/recovery/worker tests.
- Repeatable isolated concurrent-user tests, current scans and successful CI.
- Owner approval of the separately prepared AML/CFT correction; the freeze remains.