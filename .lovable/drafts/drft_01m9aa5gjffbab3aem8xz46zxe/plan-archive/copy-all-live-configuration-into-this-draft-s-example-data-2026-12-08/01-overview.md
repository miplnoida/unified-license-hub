# Copy all live configuration into this draft's example data

## Goal
Give this draft the app's real configuration (sectors, sub-sectors, categories, forms, workflows, fees, returns setup, notifications setup, roles and menus) so it can be tested against the real setup. Nothing in the live app is changed: live data is only read.

## What was confirmed
- This draft's data is empty: no sectors, forms or sign-in accounts, and no reusable example-data file exists yet.
- The live app holds 26 sectors, 45 sub-sectors and 232 form templates.
- The full configuration is far larger than the 2 MB limit for reusable example data. The largest configuration sets alone are: dropdown/master lists (about 21,000 items, 9 MB), form fields (about 8,500, 2.6 MB), form versions (244, 2 MB) and notification templates (430, 1 MB).

## Consequence of choosing "All configuration"
Everything cannot fit in the reusable example data. The copy is therefore split in two:

1. Reusable core (replayed into every future draft, under 2 MB): regulators, sectors, sub-sectors, categories, the form template list, workflow and approval setup, fee setup, returns setup and reporting periods, role and permission catalogue, menus, notification event setup, subscription package and non-secret site settings, plus one invented sign-in account.
2. Full snapshot for this draft only (applied now, kept in the project as separate files, not replayed automatically): form fields and form versions, dropdown/master lists, notification templates and their versions, and supervisory methodology and policy setup.

If the core still exceeds the limit after measuring, the form template list moves to the snapshot and the plan's split is reported back with exact sizes.

## What is deliberately left out
- All accounts, passwords, sessions and profiles of real people.
- Business records: applications, licences, institutions, payments, complaints, returns filed, assessments, findings, enforcement, correspondence, documents and uploaded files.
- Logs, audit history, notification queues and delivery history.
- Secrets and connection settings (email, SMS, payment gateway, integration keys).
- AML/CFT case data. Only the AML/CFT configuration is copied, read-only; the freeze on the live app is unaffected.

## Steps
1. Inventory every configuration set and its dependencies, and measure each one's size.
2. Sensitivity review before anything is written: scan the configuration for real names, email addresses, phone numbers and keys (for example in notification templates, workflow assignees, settings and "created by" fields). References to real staff are blanked or pointed at the invented account; anything containing a secret is excluded. Report what was found.
3. Create the invented sign-in account `demo@example.com` with Super Administrator access so every screen is visible in the draft. No real email address is used.
4. Write the reusable core, then the snapshot files, in dependency order.
5. Apply both to this draft in a single transaction each, and fix any rows the draft rejects.
6. Verify: compare row counts with live per set, then sign in on the draft preview and check that sectors, sub-sectors, categories and forms appear in Master Configuration, Form Management and New Application.
7. Report exact counts copied, anything excluded and why, and the demo sign-in details.

## Things to know
- This is a snapshot. It goes out of date as soon as the live configuration changes, and changes made in the draft never reach the live app's data.
- Future drafts receive only the reusable core automatically; the full snapshot must be applied again there on request.
- No emails are sent, nothing is published and no live record is modified.

## Technical details
- Source: `lovable supabase query --environment production` (read-only), exported per table as plain `INSERT` statements; `psql` targets only this draft.
- Files: `db/seed.sql` (core, < 2 MB, self-contained) and `db/snapshots/NN-<area>.sql` (draft-only extras), with a short note in `AGENTS.md` on how to apply the snapshots.
- Table selection is driven by foreign-key order from the catalog; candidates include `regulators`, `sectors`, `sub_sectors`, categories, `form_templates`, `form_versions`, `form_fields`, `master_data_items`, `approval_workflows`, `approval_steps`, `workflow_templates`, fee tables, return obligations and `reporting_periods`, `sec_permissions`, `sec_role_permissions`, `sec_role_template_permissions`, `sec_navigation_items`, `permissions`, `permission_actions`, `role_permissions`, `notification_event_configs`, `notification_event_channel_templates`, `notification_templates`, `notification_template_versions`, `system_subscription_package`, `supervisory_methodology_*`, `supervisory_policy_component` / `_profile_*`.
- Excluded by rule: the whole `auth` schema, `profiles`, `sec_user_roles` of real users, `cert_fixture_objects`, `qa_identity_registry`, `worker_invocation_tokens`, every `*_log(s)`, `*_event`, queue and history table.
- User-id columns (`created_by`, `updated_by`, assignees) are set to NULL where nullable, otherwise to the demo user's id.
- Seed user: `auth.users` + `auth.identities` rows with empty-string token columns; role granted in the seed. Guards such as `trg_sec_user_roles_no_self_grant` and config-change triggers fire on insert because `psql` cannot disable triggers; any row they refuse is reported rather than worked around by changing how data is structured.
- Storage objects (logos, form attachments) are not copied; only their configuration rows.
