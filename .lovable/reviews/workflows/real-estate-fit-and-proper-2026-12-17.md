# Real Estate licence approval: Fit & Proper declared REQUIRED (2026-12-17)

Trigger: final approval of APP-2026-002050 refused with BUSINESS_CONFIGURATION_REQUIRED
(gate fit_and_proper, "Regulator has not declared whether fit & proper applies to this licence type").
All other gates passed (registration_handoff, workflow, forms_documents, fees 100, coordination).

Owner decision (question card "Fit & Proper"): Required.

## Statement run
```sql
INSERT INTO public.licensing_gate_configs (gate_key, applicability, regulator_id, sector_id, sub_sector_id, category_id, notes, is_active)
VALUES ('fit_and_proper', 'REQUIRED', '074dbd46-12dd-43da-9076-8a335d88b9cf', '7cdfbbba-ee15-4da1-a88a-41845255dcc2', 'c1595a5b-83ab-4342-b844-ba505732f8d5', '0446439e-daae-4034-99ea-4b4a89acdece', 'Owner decision 2026-12-17: Fit & Proper is required before approving Real Estate - Property Developers - Residential licences.', true);
```

## Rollback (not run) — retire, do not delete
```sql
UPDATE public.licensing_gate_configs
   SET is_active = false, retired_at = now()
 WHERE gate_key = 'fit_and_proper' AND applicability = 'REQUIRED'
   AND regulator_id = '074dbd46-12dd-43da-9076-8a335d88b9cf'
   AND category_id = '0446439e-daae-4034-99ea-4b4a89acdece' AND retired_at IS NULL;
```

## Known consequence
APP-2026-002050 has no application_fp_links rows and no entity yet; the gate now reads
REQUIRED_AND_INCOMPLETE ("No fit & proper assessment is linked to this application").
No screen links a Fit & Proper assessment to an initial licence application
(application_fp_links is written only by the post-licence path). Application, payment and
workflow records were not changed.

## Revision 06:45 UTC — owner changed the decision to Not required
```sql
UPDATE public.licensing_gate_configs
   SET applicability = 'NOT_APPLICABLE',
       notes = 'Owner decision 2026-12-17 (revised 06:45 UTC): Fit & Proper is not required before approving Real Estate - Property Developers - Residential licences. Linked assessments or registered roles are still evaluated ahead of this declaration.'
 WHERE gate_key = 'fit_and_proper'
   AND regulator_id = '074dbd46-12dd-43da-9076-8a335d88b9cf'
   AND category_id = '0446439e-daae-4034-99ea-4b4a89acdece'
   AND retired_at IS NULL;
```
Rollback (not run): same retire statement as above without the `applicability = 'REQUIRED'` filter.
