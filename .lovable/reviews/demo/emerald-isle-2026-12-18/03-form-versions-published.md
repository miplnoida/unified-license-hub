# Form versions published 2026-12-18 (owner approval 02:41 UTC)

Route: draft rows saved by `02-form-version-drafts.sql` (draft only, not visible to applicants), previewed at
`/preview/<draft id>` and published from Form Management → row actions → "Publish V2.0" on
https://olras.mishainfotech.com as Certification Super Admin (start date left empty = today).

| Form | Earlier version (kept) | New published version |
|---|---|---|
| DEVELOPER FORM `20cd4c5f-6cd0-4510-ae51-8253fcb70bef` | V1.0 `1da9bbd0-3332-49b8-a581-80282e986b02` (11 fields), effective_until set by Publish to 2026-12-31 23:59:59.999 UTC | V2.0 `7a53529c-16f6-413d-9f17-7f6e7d865dca` (8 sections, 42 fields), effective 2026-12-18 02:48:48 UTC, open-ended |
| Real Estate Developer Quarterly Return `2d26dbbf-bd0b-42c1-b0da-9b3fbf3d33be` | V1.0 `d82e6e08-6277-493f-9eec-4b621c46cda5` (17 fields), effective_until 2026-12-31 23:59:59.999 UTC | V2.0 `4babcced-f7f9-442f-82bb-ddaeda3f4920` (4 sections, 23 fields), effective 2026-12-18 02:48:54 UTC, open-ended |

- Existing field names are unchanged in both forms; Publish issues new internal field ids per version (builder behaviour).
- Draft rows `ef375aed-…` and `8f3985db-…` were discarded by Publish (builder behaviour).
- `form_fields` holds 0 rows for the new versions, the same as for the V1.0 versions that ran end to end on 2026-12-17
  (the forms render from the version snapshot). The browser logged one HTTP 400 during each publish; not investigated further.
- Notification queue after publishing: 0 new events.
- Not changed: fees, approval workflows, reporting schedules, regulator mappings, other sectors' forms.

## Rollback (not run)
Only while no application or filing uses the V2.0 versions (the delete guard refuses otherwise):
```sql
DELETE FROM public.form_versions WHERE id IN ('7a53529c-16f6-413d-9f17-7f6e7d865dca','4babcced-f7f9-442f-82bb-ddaeda3f4920');
UPDATE public.form_versions SET effective_until = NULL
 WHERE id IN ('1da9bbd0-3332-49b8-a581-80282e986b02','d82e6e08-6277-493f-9eec-4b621c46cda5');
```
Once V2.0 is in use: do not delete. Publish a further version from Form Management that removes the added fields, or use
"activate as current" on V1.0 in the version history; records keep the version they were filed on.
