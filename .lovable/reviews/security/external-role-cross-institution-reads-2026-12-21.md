# Finding S17 - institution roles pass staff-only checks (found in the approved S16 access tests, 2026-12-21)

Status: Item 1 approved by the owner at 07:38 UTC and applied as change 0136. Item 2 is NOT CHANGED and needs separate approval.

## What was observed (read-only, certification accounts only)
- After the Secondary User's access to Coral Harbour Bank Limited was ended (UAR-2026-A83C33C6), that user was correctly refused the institution profile (403), the obligations calendar (0 rows), access requests (0 rows) and filings (0 rows).
- The returns summary service still answered: 3 obligations, 11 overdue, 8 recent filings, 20 metric values. The same service answered for the QA-E3 institution, which the user never belonged to.
- The same user could read one other person's membership row in Coral Harbour and in QA-E3.
- The Primary User account behaved the same way.

## Cause
- The roles "Licensee Primary User", "Licensee Secondary User" and "Entity Primary Point of Contact" (type external) hold permissions in staff modules: returns_management.view, entity_membership.view, license_management.view, compliance_management.view, regulatory_requests.view, user_management.view; the Point of Contact role also holds entity_membership.manage / revoke / verify.
- `returns_require(action)` and about 60 read/write rules test only "holds the permission", not "is internal staff". A permission meant for the holder's own institution therefore opens every institution.
- Today each of these three roles has exactly one holder, all certification accounts. No genuine institution user holds them. Exposure starts the moment one is assigned to a genuine user.

## Proposed change, item 1 (the two proven reads)
```sql
CREATE OR REPLACE FUNCTION public.returns_require(_action text) RETURNS void
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public' AS $$
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Authentication required' USING ERRCODE='42501'; END IF;
  IF public.is_super_admin(auth.uid()) THEN RETURN; END IF;
  IF public.sec_is_internal_user(auth.uid())
     AND public.has_permission(auth.uid(), 'returns_management', _action) THEN RETURN; END IF;
  RAISE EXCEPTION 'Not authorised for returns %', _action USING ERRCODE='42501';
END $$;

ALTER POLICY eum_read_own_or_internal ON public.entity_user_memberships
  USING (user_id = auth.uid()
         OR (public.sec_is_internal_user(auth.uid())
             AND public.sec_has_permission(auth.uid(), 'entity_membership', 'view')));

ALTER POLICY eum_manage ON public.entity_user_memberships
  USING (public.sec_is_internal_user(auth.uid())
         AND public.sec_has_permission(auth.uid(), 'entity_membership', 'manage')
         AND (user_id <> auth.uid() OR public.is_super_admin(auth.uid())))
  WITH CHECK (public.sec_is_internal_user(auth.uid())
         AND public.sec_has_permission(auth.uid(), 'entity_membership', 'manage')
         AND (user_id <> auth.uid() OR public.is_super_admin(auth.uid())));
```
- Undo: restore the three definitions above without the `sec_is_internal_user` condition (current text is in this file's Cause section and in the database history).
- Impact: staff are unaffected (every staff holder of these permissions has an internal role - checked). Institution users keep everything that goes through their own membership. The three certification accounts lose the cross-institution reads; on the staff filing page they would no longer open the version comparison, which is a staff screen.
- Tests: repeat `/tmp/browser/partial-s16` probes - summary 403 for ended and never-member institutions, 0 other-member rows; Primary User still sees own institution summary, calendar and Authorised users; Returns Officer still opens a filing and its comparison.

## Item 2 (wider class, needs its own review)
About 60 rules on licence decisions, lifecycle matters, notices, representations, terms, return configuration and regulatory requests use the same "permission only" test. Each needs the same internal-staff condition or an own-institution condition. Not probed one by one; no change proposed until item 1 is approved and a rule-by-rule list is prepared.

## Item 1 retest evidence
- Primary and Secondary User: own Coral Harbour summary 200; other institution summary 403; direct membership reads expose zero other-user rows.
- Secondary User: existing revoked institution summary 403; historical own memberships still readable by design.
- Own Returns selectors and Primary User's Authorised users screen work; Returns Officer's filing/version comparison works.
- No records, access dates or roles changed. Ten regression tests pass; build OK. Fresh full expired/future-date S16 run is not claimed complete.
