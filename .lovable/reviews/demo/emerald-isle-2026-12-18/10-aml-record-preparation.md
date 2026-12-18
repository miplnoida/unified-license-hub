# Emerald Isle AML/CFT record preparation — 2026-12-18

## Scope and original state
Entity: 5aad857e-894a-4aa2-890b-0796bb963e5a (Emerald Isle Realty Ltd.).
Existing applicable AML/CFT perimeter: 44dc4d53-3765-4fff-b1ff-e48ee768549b; unchanged.
No existing supervisory assessments or entity risk state found for this company.
Real Estate sector and company lead regulator are unassigned; no change authorised.
Published-site assessment picker resolves AML-CFT-RBA v1.0 and offers Initial baseline AML/CFT assessment from the MIPL reference package. The package explicitly does not satisfy approved policy profile readiness.
Staff identity: 4248640c-3397-4cf6-a274-fa09bad4ba64; durable QA registry entry confirmed before a create attempt.

## Intended synthetic narrative
Initial review of residential development activity, purchaser identification, beneficial ownership verification, source-of-funds checks for buyer deposits and stage payments, overseas purchaser exposure and ongoing monitoring. No invented external screening results. No chosen risk rating.
Review period: 2026-01-01 to 2026-12-17; assessment performed through the governed browser form.

## Inventory and cleanup
No records created at pre-check. If creation succeeds, record the returned assessment ID and follow-up IDs here before further actions. Preserve the pre-existing perimeter. Cleanup must use permitted governed lifecycle actions; never delete approved risk history or directly rewrite official ratings. If no safe lifecycle action exists, stop and request an owner decision.

## Outcome — blocked, no company records changed
One governed published-site creation attempt returned HTTP 403:
`programme_not_in_effective_policy: the active policy profile FSRA-AML-CFT-POLICY 1.0 binds a different assessment programme configuration`.
The picker offered the MIPL reference assessment programmes, but the server refused this programme against the effective policy profile. No bypass or alternative programme was attempted after this refusal.
Read-back confirms assessment count 0, official risk-state count 0, original applicable perimeter unchanged. There are no newly created record IDs and no cleanup action is required.

Published-site read-only checks passed as the registered QA staff identity:
- Entity 360 `?section=aml`: No approved AML assessment of record yet.
- Entity 360 `?section=risk`: No risk rating records.
- AML/CFT Work Queue → All AML/CFT work → search Emerald Isle: No AML/CFT work items in this scope.
The general Risk rating section reads `risk_ratings`, separately from the canonical AML record. The approved plan does not authorise inventing an official rating or score by hand; this separate section remains unchanged.
Browser evidence: `/tmp/browser/emerald-aml-eligibility/creation-result.png`, `/tmp/browser/emerald-aml-readonly/entity-aml.png`, `risk-rating.png`, `queue.png`.

## Required owner decision
Separate approval to investigate and plan a targeted correction of the effective AML policy/programme resolution before company-only creation can proceed. No permission to modify FSRA policy, assign the Real Estate sector, deploy code or change shared settings is inferred from this record-preparation approval.
Assessment completion/calculation, separate-person review/approval, official-risk publication and follow-up creation remain unverified because creation was refused. General rating entry is also unfinished; no fabricated score substituted for a calculated risk.
