# Approval email link recheck — 2026-12-14

## Report and cause
- Supplied screenshots: https://prnt.sc/sK5PIB_our3g and https://prnt.sc/qxOW30I-uIqR.
- The displayed approval email is dated 2026-12-09 and links to `https://boj.skntreasury.com/login`; the browser reports `ERR_SSL_VERSION_OR_CIPHER_MISMATCH` at that retired destination.
- The approved correction was applied on 2026-12-10, documented in `approval-email-portal-link-2026-12-10.md`. This report shows an email delivered before that correction.

## Live read-only verification
- `public.site_settings` with key `portal` currently contains base URL `https://olras.mishainfotech.com` and login URL `https://olras.mishainfotech.com/login`.
- `pg_get_functiondef` for `public.trg_registration_approved_notification` confirms the current-domain fallback and payload `login_url` / `cta_url` come from this setting.
- `notification_event_configs` for `registration.approved` uses `{{login_url}}` in the sign-in text; there is no retired-domain literal in that template.
- The custom domain is connected, primary and published, with matching public routing records. This check alone does not validate TLS.
- A normal HTTPS HEAD request to the current login URL returned HTTP 200 without disabling certificate validation.
- Chromium clicked a link to the current login URL, opened a new tab, and displayed the Sign In button and password field at `/login` without bypassing TLS checks. Screenshot inspected at `/tmp/browser/approval-email-link/secure-sign-in.png`; script at `/tmp/browser/approval-email-link/check_link.py`.

## Outcome and limits
- No further application or backend change is needed for the reported obsolete email link; the earlier correction is active.
- Previously delivered emails cannot be rewritten. Recipients of the old email should use `https://olras.mishainfotech.com/login` directly.
- No approval, email delivery, credential entry, genuine-record mutation, publishing, scheduler activation or security-setting change occurred.
- A newly delivered approval email was not generated or tested. Verification covers the live source setting, trigger, template and browser destination, not a new approval-to-inbox journey.
- Only this evidence document and `roadmap.md` were changed. Preview build was already OK; no source-code changes or test modifications were required.