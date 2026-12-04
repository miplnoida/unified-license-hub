# EV-E4-34 — authorization tests and DEF-E4-76 closure (4 Dec 2026)

| Evidence | Where | Result |
|---|---|---|
| DEF-E4-76 approved address per connection, propose + second-person approval | `drizzle/migrations/0076_def_e4_76_integration_destination_approval.sql` (in-change tests, rolled back) | host change held as pending; approval fields not editable directly; proposer refused; ordinary account refused; second Super Administrator approves; same-host path change applies; reject clears; new connection never starts live |
| Backend refuses unapproved / non-https / private addresses before sending | `supabase/functions/_shared/connector/connector_test.ts` (14 tests) | pass |
| Screen wording and hold rule | `src/test/integrationDestination.test.ts` (5 tests) | pass |
| P05 own-membership refusal, other-person edit allowed, own row still readable | `drizzle/migrations/0077_verify_ev_e4_34_authorization_tests.sql` | pass (write right lent to clients inside the rolled-back block only) |
| P08 former institution user loses return review comments; current user and staff creator keep them | same | pass (test return created and rolled back) |
| P09 out-of-scope proposal refused, nothing stored | same | pass (test permissions granted by a Super Administrator, rolled back) |
| Screening provider "verified" flag: settings editor refused, Super Administrator refused, trusted backend allowed | same | pass |
| Duplicate decision: view-only refused on confirm, dismiss and direct write; records unchanged; authorised decision recorded | same | pass |

Not exercised live: caller-chosen email recipient on the event dispatcher (needs a signed-in QA token; raising a real event could notify real people). Covered by `src/test/dispatchCallerControlledFields.test.ts` only.
