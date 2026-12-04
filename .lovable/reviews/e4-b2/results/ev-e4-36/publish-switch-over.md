# Coordinated publish: what changes for visitors, and what to switch afterwards

Published screens are older than the backend. Until the app is published:

| Area | Published screen today | Backend now | Effect until publish |
|---|---|---|---|
| Complaint tracking | Offers "reference + email" | Access code only (0080) | Email option is refused; code option absent on the old screen. Visitors cannot track until publish. |
| Registration codes | Does not send a browser value | Accepts unbound codes (transition) | Works as before; browser binding only protects visitors using the new screens. |
| Password setup link | Old reset page | One-time set-password link | Link opens and sets a password; the forced-change completion call exists only on the new page - not verified end to end. |
| Certificate, acknowledgement, audit export, registration file | Ask for a link | Still answer with a link, now valid 30 seconds | Works as before. New screens receive the file itself. |
| Other documents | Request a 5-minute link from storage | Unchanged | Works as before; link survives revocation for up to 5 minutes (old screens only). |

After publishing, in this order:
1. `REGISTRATION_BINDING_REQUIRED = true` in `supabase/functions/_shared/registrationBinding.ts`, redeploy the three registration functions.
2. Remove the 30-second link branches (`LEGACY_LINK_SECONDS`) from audit-export, registration-file-access, generate-license-certificate, application-acknowledgement.
3. Apply `sql/v14/post-publish-switch.sql` after one signed-in QA check.
