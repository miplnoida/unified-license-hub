# Registration approved email linked to a retired address — 10 Dec 2026

Cause: `site_settings.key = 'portal'` held `https://boj.skntreasury.com` (set 14 Aug 2026; certificate no longer valid, ERR_SSL_VERSION_OR_CIPHER_MISMATCH). `trg_registration_approved_notification` reads it and had the same address as fallback. No other function or screen uses it.

Owner approval: question card answered "Yes, use olras.mishainfotech.com" (09:58 UTC).

Applied to the shared database:
1. Migration `0094_registration_approved_email_portal_fallback` — fallback only: `'https://boj.skntreasury.com'` -> `'https://olras.mishainfotech.com'`.
2. Data:
   UPDATE public.site_settings SET value = jsonb_build_object('base_url','https://olras.mishainfotech.com','login_url','https://olras.mishainfotech.com/login'), updated_at = now() WHERE key = 'portal' AND value->>'base_url' = 'https://boj.skntreasury.com';
3. `db/seed.sql` portal row updated to match (new draft databases).

Rollback:
   UPDATE public.site_settings SET value = '{"base_url": "https://boj.skntreasury.com", "login_url": "https://boj.skntreasury.com/login"}'::jsonb WHERE key = 'portal';
   -- and re-create the function with the previous fallback literal (body otherwise identical to 0094).

Not done: no approval was performed and no email sent; verification is read-back of the setting and function only.
