# Content Management in Administration Settings

## Requested location
Retain the existing Administration → System & Integrations → Settings screen shown in the owner's second screenshot. Content Management is now the card immediately after Branding, rather than near the bottom. It is a keyboard-operable link and retains `content_management.view` filtering. No navigation catalogue, role grant, server command or legal content changed.

The first supplied screenshot shows the custom-domain live website returning 404 at `/settings/content`. The preview code defines this route; no publishing action was performed in this request. This report does not certify the live deployment.

## Checks
- 15 tests passed across Settings navigation/permission filtering, editor rules, public page and policy utilities.
- Python Playwright at the running server, 1280×1800: actual Settings and editor modules mounted with their providers in an isolated harness. Security context and all content reads/writes intercepted; not a real staff session or a server authorization test.
- Card keyboard activation opens the manager. Both policy editors tested using normal select-all typing; preview, save, publish disabled before save, cancelled publish, confirmed publish, Edit → new draft, published copy retained during draft, second publish, archived history View, manager status and public route display exercised.
- Public routes rendered the updated fixture content. The actual protected admin route redirected a signed-out visitor to Sign In.
- Mobile at 390×844: Settings link and manager reachable.
- No page errors. No genuine account used, no real rows written, no emails, no publishing, no QA identities created.

Browser script and output: `/tmp/browser/content-settings/check.py`, `/tmp/browser/content-settings/out.txt`. Temporary fixture wording was never stored in the app's database.

## Remaining verification
Real authorized staff navigation, server-backed save/publish/history and the live deployment remain unchecked. Preserve the standing no-publish and no-real-record-change restrictions.