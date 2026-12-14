# Content Management — Privacy Policy and Terms & Conditions (2026-12-14)

## What was built
- Migration `drizzle/migrations/0117_content_management_policy_pages.sql`: table `content_page_versions`, commands `content_page_save_draft`, `content_page_publish`, public read `content_page_public`, permission area `content_management` (view, create, edit, preview, publish, view_history), route and search entry for `/settings/content`.
- Admin: `/settings/content`, `/settings/content/privacy-policy`, `/settings/content/terms-and-conditions`.
- Public: `/privacy-policy`, `/terms-and-conditions` (`/privacy` and `/terms` redirect).
- Links: landing footer, registration declarations (and builder preview), Sign In page.

## Rollback
`DROP FUNCTION content_page_public(text), content_page_publish(uuid), content_page_save_draft(text,text,text), content_plain_text(text); DROP TABLE content_page_versions;` then delete the `content_management` rows from `sec_navigation_items`, `sec_routes`, `sec_permissions`, `sec_modules`, `permissions`, `permission_actions`, `permission_modules`, `rbac_module_scopes`, and `content_page_public` from `sec_anon_execute_allowlist`. Not run.

## Verified
- 13 new tests + 50 existing related tests pass; build OK.
- Browser, signed out: both public pages open and say "not published yet"; old addresses redirect; footer and Sign In links open the pages; stubbed published content renders headings, lists, link and table on 1280 and 390 px with no sideways scroll and without running script; admin URL sends a signed-out visitor to Sign In.
- Negative API checks as a signed-out caller: save and publish refused (42501), version table returns no rows, public read returns only published content (none yet).

## Not verified
- Signed-in administrator journey (save draft, preview, publish, edit published → new draft, publish update, history) — no staff sign-in used.
- The editor toolbar in a real browser session.

## Notes
- Preview is a screen-level permission (no separate server command); view, create, edit, publish and history are enforced by the server.
- Registration declaration links previously pointed to an external address in stored configuration; the stored value is unchanged, the screen now opens the managed pages for links labelled Privacy Policy / Terms & Conditions.
- No legal text was written or seeded.
