# How the approved applicant, the institution and the legal licence holder are linked

Written before any ownership change is proposed. Read-only trace in the isolated QA draft (own test database), 9 Dec 2026. No licence record was changed.

## Worked example (rows in this draft)

| Record | Id (short) | Created when | Points to |
|---|---|---|---|
| Applicant account (registered on the public pages, approved by the reviewer) | bd61a940 | Registration approval | - |
| Application APP-2026-000001 | 4411fd39 | Applicant starts a draft | applicant = bd61a940 |
| Licence LIC-2026-000001 | 18d8f60d | Final approval + Finance verification (`provision_application_entity`) | **holder = bd61a940 (the applicant account)**, application = 4411fd39 |
| Institution "Castries Cooperative Credit Union Ltd" | 9b5172e6 | Same moment, by the same routine | applicant = bd61a940, licence = 18d8f60d |
| Institution-licence link | 9680c06f | Same moment | institution 9b5172e6 <-> licence 18d8f60d, primary, source "LICENCE_ISSUANCE" |
| Primary User account (created on Licensee Web Users) | d1e37bf6 | Later, by staff | institution = 9b5172e6 |

So at issue the system records three links for one licence:
1. licence -> holder: the **applicant's account**;
2. institution -> licence (on the institution record);
3. institution <-> licence link row (dated, primary).

The institution is the legal holder in business terms; the applicant account is the person who filed.

## Who reads which link

| Reader | Link used | Result for the Primary User |
|---|---|---|
| My Licences, Licensee Dashboard, My Institution | all three (`entity_license_entitlements`) | Licence is shown (browser, `scripts/y2.py`) |
| Post-licence page, list of licences to choose | all three | Licence is offered and pre-selected, reported with institution 9b5172e6 |
| Creating the request (`create_application_draft` -> `resolve_post_license_intake_context`) | **link 1 only** (holder) | Refused: "LICENSE_ENTITY_MISMATCH" - the holder is the applicant account bd61a940, the page claims institution 9b5172e6 |
| Entitlement check inside creation (`can_act_on_specific_license`) | **link 1 only** | Would refuse next for the same reason |
| Licence actions, expiry reminders, certificate | link 1, read as "the user who holds it" | Unaffected |
| Public complaint intake, rule engine | link 1, read as "the institution" | Uses the applicant account id as if it were the institution |

Conclusion: the Primary User does find the issued licence everywhere it is displayed. Only the creation checks disagree, because they treat the holder as the institution while licence issue stores the applicant account there. The holder field carries two meanings.

## Options (none applied)

| Option | What changes | Existing licences | Effect / risk |
|---|---|---|---|
| A. Creation checks follow the institution links (prepared as P6) | Two read routines resolve the institution the way the lists already do | Untouched | Smallest change; fixes requests for licences already issued; the holder field keeps two meanings |
| B. Licence issue stores the institution as holder | `provision_application_entity` for new licences | Untouched, so existing licences still fail unless A is also done or records are corrected | Readers that treat holder as a user (reminders, licence actions, "held personally" list) must be re-checked |
| C. Correct holder on existing licences | Data change to licence records | **Changed** | Not proposed: instruction is to leave licence records untouched |

Recommended for decision: A now (P6), B as a follow-up design decision. P6 could not be trial-run here (this draft's direct connection may not change routines), so it is unproven until applied in a test environment.
