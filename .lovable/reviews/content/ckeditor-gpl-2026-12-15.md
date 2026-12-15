# CKEditor 5 free GPL edition — 2026-12-15

## Owner decision
Use CKEditor 5's free edition; no commercial licence key is available. Content Management now uses the literal `GPL` licence key supported by self-hosted CKEditor 5.

## Changes
- `src/lib/ckeditorLicense.ts`: enables `GPL`; blank keys remain refused and commercial keys remain supported.
- `src/components/content/PolicyRichTextEditor.tsx`: loads CKEditor with the free GPL configuration.
- Updated the editor licence test and the Content Management project memory.

## Verification
- `bunx vitest run src/test/policyEditorChoice.test.tsx src/test/policyPages.test.ts src/test/policyConsent.test.tsx src/test/contentSettingsNavigation.test.tsx`: 4 files, 15 tests passed.
- Preview build log after the change: `build OK`.
- Isolated Chromium check at 1280×1800 opened `/settings/content/privacy-policy`, created a draft in the browser fixture, loaded stored heading/paragraph/table content, confirmed all 18 requested toolbar tools, typed text, and opened Preview with the edited content.
- Browser result: no page errors and no write requests. All remote responses were mocked; no real account or business records were used.

## Not checked
No real signed-in save or publish was performed. Existing published policies and all other records are unchanged; the app was not published.
