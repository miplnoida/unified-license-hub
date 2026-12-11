## RET-09 line changes

In every routine below, only the staff branch changes. Old line (with `auth.uid()` or `v_uid` as the routine already has it):

```text
OR public.has_permission(auth.uid(),'returns_management','view')
```

New line:

```text
OR (public.sec_is_internal_user(auth.uid())
    AND NOT public.has_external_role(auth.uid())
    AND public.has_permission(auth.uid(),'returns_management','view'))
```

The `is_super_admin` line above it and the `entity_membership_capability(… 'returns.view')` line below it are not edited.

| # | Routine | Line changed |
|---|---------|--------------|
| – | `returns_can_view_filing_scope` (shared helper) | line 8 |
| 1 | `returns_filing_queue_v2` | none – line 21 calls the helper |
| 2 | `returns_filing_queue_counts` | none – lines 18 and 23 call the helper |
| 3 | `returns_filing_workflow_state` | none – line 12 calls the helper |
| 4 | `returns_filing_related_cases` | none – line 11 calls the helper |
| 5 | `returns_resolve_legacy_filing` | none – line 9 calls the helper |
| 6 | `returns_filing_metrics_display` | line 26 (its own copy of the check) |
| 7 | `returns_filing_detail` | line 12 |
| 8 | `returns_filing_queue` | line 24 |
| 9 | `returns_metric_series` | line 17 (confirmed: same open check) |
| 10 | `returns_entity_calendar` | line 20 |
| 11 | `returns_new_return_options` | line 9 |

Line numbers are those of the current definition as the database prints it. The three read rules on filing evidence, extensions and overdue events call the helper and inherit the change without being rewritten.

**Staff results stay the same** for any account that is internal and has no external role. An account that holds an internal returns role and also a legacy applicant/licensee role would stop passing the staff test, as it already does for filing. This draft has no user data to count such accounts; the review note will include the read-only query to run against the app before accepting.
