# Flagged test Super Administrator - snapshot and removal package (prepared, NOT executed)

Account: `agent-test+ffde361b@example.com`, id `9231f773-da9e-40ae-aef2-af50312faf36`. Read-only snapshot taken 2 Dec 2026.

## Origin
- Created 30 Nov 2026 08:01:36 UTC; server-side creation details read `created_by: lovable-agent`, `thread_id: main`; email auto-confirmed; no invitation; email-and-password identity only. It originated from earlier automated testing (E1 preparation), not from User Management and not from public sign-up.
- Never signed in with a password (no last sign-in), 0 sessions. Blocked until 6 Nov 2126.
- Activity log: one entry, 30 Nov 08:01:57 UTC, creation of the "QA-E1 Workflow" registration workflow.
- Compliance audit trail: the Super Administrator grant IS recorded (30 Nov 08:01:42 UTC, twice, by the two audit triggers on the role table), but with actor `SYSTEM` and no acting user - it was a direct backend write. It does not appear in the main Activity log.

## Role assignments (snapshot)
| Source | Row | Value | Created |
|---|---|---|---|
| Legacy role list | `c99423c8-c72f-46ef-939a-e87d5603fb30` | super_admin | 2026-11-30 08:01:42.575711+00 |
| Legacy role list | `aa708274-549a-44eb-a473-820fd42eae25` | applicant | 2026-11-30 08:01:36.827625+00 |
| Older role list | role `b9b48b7d-8ace-4257-b62e-06b58b3c6442` | Applicant | 2026-11-30 08:01:36.827625+00 |
| Current role assignments | none | - | - |
| Profile | role applicant, type primary, status active, no regulator, no institution | - | - |

## Every effective source of its privileged authority
The Super Administrator check reads only the legacy role list. The single row `c99423c8-...` is therefore the only source. There is no break-glass assignment, no administrator role in the current or older list, and the profile says applicant. Removing that one row removes all privileged authority; the account keeps only applicant-level entries and stays blocked.

## Legitimate Super Administrators (confirmed operational, unchanged)
| Account | Legacy level | Break-glass assignment | Profile | Blocked | Last sign-in |
|---|---|---|---|---|---|
| rohit@mishainfotech.com | super_admin | active | active | no | 30 Nov 2026 |
| super_admin@mishainfotech.com | super_admin | active | active | no | 2 Nov 2026 |

## Statement and undo
`sql/v3/flagged-superadmin-removal.sql`, `sql/v3/flagged-superadmin-removal.rollback.sql`.

## Side effects to expect
- Two compliance-audit entries (the two audit triggers) recording the removal.
- One "role changed" notification event. The address matches the QA pattern, so email is withheld; in-app notices to administrators are still produced (DEF-E4-13, corrected by S14). If S14 is executed first, no genuine administrator receives it.
- Nothing is deleted from the account, its sessions (none), its history or its blocked status.

## Post-checks
Super Administrator count = 2; the flagged account has no privileged role in any source; still blocked; account row and audit entries present.

## Separate defect recorded
DEF-E4-17 (High): a Super Administrator grant made by a direct backend write has no identified actor and does not appear in the main Activity log (only in the compliance trail as SYSTEM). Also noted: the role table carries two identical audit triggers, so every change is recorded twice.
