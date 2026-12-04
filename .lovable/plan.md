# Security closure and verification — execution plan (4 Dec 2026)

Approving this starts execution straight away. Everything in group 1 is applied without a further round; group 2 is the single final approval package you asked for.

## 1. Applied on approval (no further questions)

### 1.1 DEF-E4-76 — approved address list for provider connections
- New approved-address list: one entry per connection, holding the host the connection may send to.
- Seeded from the addresses the 15 existing connections hold today (the two screening connections point at this project's own backend), so nothing that works now stops.
- Sending is refused unless the connection's address matches its approved entry; the existing https/private-address guard stays.
- Changing an address in Settings no longer takes effect on its own: the change is recorded as "proposed" and a second person (Super Administrator, not the proposer) must approve it. History is kept.
- The Settings screen shows the pending state and the approver action.

### 1.2 Database tightening
- **W-DYN**: the 9 configuration routines that assemble commands from input are rewritten to fixed commands; same results, previous text saved.
- **W-CFG**: internal settings tables become readable only by staff with the matching permission; the lists applicant forms read are kept readable (checked form by form before applying).
- **S7 profile visibility**: other people's profile details become readable only through name-only look-ups for the screens that list people; each screen in the S7 reader list is switched first, then the broad read rule is narrowed.
- **P12 (non-AML part)**: examination and finding records limited by supervision domain in the database for prudential and conduct. The AML/CFT part is prepared only (group 2), because of the AML/CFT freeze.

### 1.3 Feature-level security improvements
- **Registration codes**: a code is tied to the browser session that requested it; answers no longer reveal whether an address is registered, verified or rate-limited; one person cannot use up another's attempts.
- **Credential delivery**: account creation sends a one-time set-password link instead of a temporary password (QA accounts still receive nothing by email).
- **File access**: files are served through the permission-checked function; five-minute links are no longer handed out, so revocation is immediate.
- **Acknowledgement**: the record is created at submission; the panel becomes read-only.
- **AI assessment**: starting one requires edit or workflow-action permission, not view.

### 1.4 Verification
- **Three remaining Criticals** (caller-chosen email recipients, provider "verified" flag, duplicate decisions by view-only staff): real refusal/allowed tests run as a view-only persona, a settings editor and a triage officer, inside rolled-back transactions, plus live calls to the functions with a signed-in QA token.
- **P05, P08, P09**: test personas and a test filed return are created inside a rolled-back transaction (roles granted as the TEST Super Administrator, per the standing rule), so each refusal is actually exercised. Nothing is kept.
- **Signed-in browser verification** with the controlled QA accounts for every item still marked Fixed — Verification Pending. If sign-in to a named QA account is refused again, I continue with everything else and list the exact cases that still need a QA session; none will be marked PASS without the browser run.
- One full regression, lint baseline, build, then the quick and deep security scans after the last change.

## 2. One final approval package (prepared today, applied only on your yes)

Each of these removes access that real people have today, so it is delivered with exact SQL, who is affected, tests and rollback:

| Item | What it does | Who loses access today |
|---|---|---|
| Item E | Licence and institution actions limited to the officer's regulator scope | Staff with no regulator assignment (you instructed that regulators are not assigned automatically) |
| P11 | Signed-out complaint tracking by access code only | Complainants on 18 of 27 complaints, which have no access code yet; the package includes issuing codes as an option |
| P12 (AML/CFT part) | AML/CFT examinations and findings limited by domain | Staff outside the AML/CFT domain; needs your release from the freeze |

## 3. Final report
One consolidated report: every finding with status (implemented / deployed / verified), evidence references, scan results, regression result, certification totals and GO/NO-GO.

## Safeguards kept
No genuine business record edited, no regulator auto-assigned, Apex memberships and Primary User containment untouched, AML/CFT functional freeze kept, no real emails, no publishing, second sign-in check not enabled for anyone.

## Technical details
- 1.1: table `integration_destination_allowlist` (connection id, host, status, proposed_by, approved_by), a trigger on `integration_connections.base_url`, a check in `executeConnector` and `integration-test-connection`, RPCs `integration_destination_propose` / `_approve` with maker-checker.
- 1.2: one migration per group (W-DYN, W-CFG, S7, P12) so each can be reverted alone; in-migration rolled-back self-tests as in change 0075.
- 1.3: `send-registration-otp` / `verify-registration-otp` (session binding), `create-web-user` + `manage-web-user` (recovery link), a `file-download` function replacing signed URLs in `src/lib` storage helpers, `submit_application` (acknowledgement), AI assessment function permission.
- 1.4: persona tests saved under `.lovable/reviews/e4-b2/results/ev-e4-34/`.
