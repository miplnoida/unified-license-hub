# DEF-E3-39 — only a Super Admin can generate or see reports

**What happens:** staff who hold the report "view" and "create" permissions press Generate, nothing appears, and Report History stays empty.
**Cause:** the rule that lets staff read saved reports checks for a permission named `report_management.view`. The real permission is named `view`, so the check is never true for anyone except a Super Admin. The newly saved report cannot be read back and the whole action is refused.
**Proposed change (one access rule on saved reports; nothing else):**

```sql
ALTER POLICY "Internal users read reports" ON public.reports
  USING (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'view'::text));
```

**Effect:** staff who already hold the report view permission can see saved reports (54 exist today) and generate new ones if they also hold create. External users stay blocked by the existing separate rule. Report contents are still produced only under the caller's own data scope.

**Undo:**

```sql
ALTER POLICY "Internal users read reports" ON public.reports
  USING (is_super_admin(auth.uid()) OR has_permission(auth.uid(), 'report_management'::text, 'report_management.view'::text));
```

**Point to weigh:** saved reports hold up to 500 preview rows produced under their author's scope. With this change any staff member with report view can open another person's saved report. If that is not intended, the alternative is "own reports only" for non-admins.
**Retest:** analyst generates, sees history and exports; officer without create is refused; applicant and signed-out refused; zero emails.
