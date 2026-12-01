# DEF-E3-19 — the Approver cannot see or decide a variation

## What happens
- QA Officer opened VAR-2026-00001 on LIC-2026-000168 (persisted, "under assessment").
- The QA Approver opens the same licence and sees "No variation has been requested for this licence", so there is no Decide button.
- Deciding itself is already allowed for the Approver: the decide step requires the "approve licences" permission, which the Approver/Decision-Maker role holds, and it refuses the officer who opened the variation.

## Root cause
The function that lists variations for the licence page, `license_variation_case`, returns rows only to accounts holding one of the older-style staff roles (super admin, admin, supervisor, licensing officer, analyst, developer). The QA Approver holds only the current Approver/Decision-Maker role, so the list comes back empty. The licence page itself (`license_case`) already uses the current rule: Super Admin, or the "view licences" permission.

## Proposed change — one function, one line
Make the variation list use the same rule as the licence page, in addition to the existing one. Nothing is removed: everyone who can see variations today still can.

```sql
CREATE OR REPLACE FUNCTION public.license_variation_case(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'variation', to_jsonb(v),
           'items', COALESCE((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.created_at)
                                FROM public.license_variation_items i WHERE i.variation_id = v.id), '[]'::jsonb)
         ) ORDER BY v.requested_at DESC), '[]'::jsonb)
    FROM public.license_variations v
   WHERE v.license_id = _license_id
     AND (public.is_internal_staff_user(auth.uid())
          OR public.is_super_admin(auth.uid())
          OR public.has_permission(auth.uid(),'license_management','view'));
$function$;
```

## Undo — the exact definition in place now
```sql
CREATE OR REPLACE FUNCTION public.license_variation_case(_license_id uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
           'variation', to_jsonb(v),
           'items', COALESCE((SELECT jsonb_agg(to_jsonb(i) ORDER BY i.created_at)
                                FROM public.license_variation_items i WHERE i.variation_id = v.id), '[]'::jsonb)
         ) ORDER BY v.requested_at DESC), '[]'::jsonb)
    FROM public.license_variations v
   WHERE v.license_id = _license_id AND public.is_internal_staff_user(auth.uid());
$function$;
```

## Impact
- Who gains sight of variations: staff who already hold the "view licences" permission (they can already open the licence page). No applicant, licensee or signed-out visitor gains anything.
- Not changed: the decide and open steps, their permissions, the maker-checker rule, the table access rules, any role or role assignment, any existing record, who may call the function.
- Not included (same root cause, left as recorded findings): seven other licence-page panels use the same older-style check — appeals, appealable decisions, fee ledger, fee configuration overview, fee simulation, related cases, verification. For the Approver these show as empty or "could not be loaded". They are not needed to decide the variation.

## Retest after applying
1. QA Approver sees VAR-2026-00001 and decides it; licence page shows the decision after reload.
2. Opening officer still refused (maker-checker). QA Analyst still cannot open the licence.
3. A signed-in applicant account still gets an empty list (read-only check).
4. Zero external emails.
