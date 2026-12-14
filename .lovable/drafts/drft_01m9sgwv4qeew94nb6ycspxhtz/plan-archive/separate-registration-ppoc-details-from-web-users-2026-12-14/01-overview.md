# Separate registration PPOC details from Web Users

## Why PPOC Mappings appear now

The shared **Web Users** table explicitly loads active `ppoc_entity_mappings` and shows them as additional institutions each portal account may act for. That is delegated access, not the Principal Point of Contact captured during applicant registration.

## What will change

- Remove the **PPOC Mappings** column, its explanatory note and the mapping-only data loading from **Web Users**. The table will continue to manage Primary and Secondary portal accounts exactly as before.
- Add a **PPOC** tab beside **Web Users** on Entity 360 and the institution detail page.
- Show the registration contact as a read-only details card: **First Name**, **Last Name**, **Email Address** and **Telephone**, using the current institution’s registration. The registration reference will identify the source record.
- Support Entity 360’s `?section=ppoc` link and institution detail’s `?tab=ppoc` link.
- Show a clear unavailable state when no registration is linked, and an error with retry when the read fails; neither will look like an empty PPOC record.
- Never display passwords, password confirmations, uploaded documents or delegated PPOC mappings in this tab.

The existing **Admin → PPOC Mappings** page and all account, mapping and licensing rules remain unchanged. No database change is needed.
