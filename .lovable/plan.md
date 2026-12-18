# Emerald Isle Realty Ltd. — presentation readiness

## Initial verification
- Recheck the company's registration, application draft and answers, licence, institution, web users and linked supervisory records before changing anything.
- Verify the residential developer form, XCD 100 fee, licensing approval levels, quarterly return definition and two-level return workflow under Apex.
- Check the Fit & Proper applicability declaration and available application/entity links without changing the licence requirement.
- Check hidden test-identity markers, email suppression and the available reports before starting any journey.

## Data rule (your decision)
- Realistic, professional Montserrat business data with invented individuals and consistent figures across every module. No DEMO, TEST, DUMMY or SAMPLE in any name, description, document, comment, assessment, finding or report.
- Test markers only where the system keeps them out of sight (the test-identity registry).
- A separate internal inventory lists every record created or changed: record ID, reference, what it links to, and how to remove or retire it.

## Business scenario (your decision)
- The company stays Real Estate → Property Developers → Residential. No new category, licence type or unrelated configuration. The XCD 100 fee and the approval workflow are kept, after verification.
- One consistent residential development story in Montserrat runs through every module:
  - Application: development projects, land ownership, planning approvals, construction arrangements, project financing, management.
  - Fit & Proper: directors, shareholders, beneficial owners, key functionaries.
  - Returns: projects, residential units, construction progress, sales, customer deposits, development costs, revenue, assets and liabilities.
  - Prudential: project financing, liquidity, debt exposure, construction delays, customer deposit exposure, financial soundness.
  - AML/CFT: property purchasers, beneficial ownership, source of funds, high-value transactions, CDD and EDD.
  - Reporting: licensing registers, ownership, financial performance, returns compliance, supervisory risks, AML/CFT.

## Confirmed regulator
- Use Apex Commercial Bank Regulatory Authority for the presentation. Do not create a Montserrat regulator or reassign regulatory ownership. The business scenario remains residential property development in Montserrat.

## Order of work
Work runs in presentation order, so that if time runs out the early modules are complete and the later ones are reported honestly as PARTIAL or BLOCKED.

### 1. Safety first
- Confirm an authorised non-production environment before creating or changing records. Preview alone is not proof of isolation: the project setup states that preview and the published app share one database. If no isolated authorised environment is available, hold all record preparation and ask for an environment decision; do not treat this plan as permission to write synthetic records into live data.
- Register the company's applicant address, and each web user address created later, as test identities so no email leaves the system. Exact statements and rollback saved under the reviews folder.
- Payments use the configured simulation only. No scheduler, publishing or real screening.

### 2. Application form review
- Look up Montserrat's published real estate and AML/CFT requirements and list them as "confirmed" or "presentation assumption" with sources.
- Compare DEVELOPER FORM against the nine areas in the brief (company, activities, ownership, management, Fit & Proper declarations, finances and source of funds, AML/CFT arrangements, premises and controls, documents and declarations).
- Correct gaps in the developer application form and, where needed, the quarterly developer return form, each through Form Management as a new version. Verify the draft's pinned version and whether it is empty first. Started applications retain their versions; move the draft to the new version through an authorised screen only if supported; if not, I stop and report rather than force it.

### 3. Application to licence
- Sign in as the applicant, fill every section with consistent company data, upload supporting documents, accept declarations, pay XCD 100 by simulated payment, submit.
- Finance verification if the payment route needs it; Licensing Officer review; final approval by a different person; licence issued.
- Read back the licence, approval history, payment, receipt and audit trail.

### 4. Web users and licensee portal
- Create one Primary User (company representative) and one Secondary User (compliance and returns officer) from the institution's Web Users tab, respecting the single Primary User rule.
- Sign in as each: dashboard, licence, post-licence services, returns, notifications, correspondence. Confirm both show in Entity 360. Credentials are never shown in chat.

### 5. Fit & Proper
- After the licence exists, record directors, a beneficial owner and key functionaries against the institution and run their assessments through the Fit & Proper workflow to a decision, using manual screening tasks only.
- The "not required" declaration for the licence gate stays as it is; the initial-application linkage limitation is reported, not worked around.

### 6. Regulatory returns
- Derive the obligation from the new licence and confirm periods and due dates (90 days after quarter end).
- Secondary User files the quarterly developer return with reconciling XCD figures; staff approve Level 1 and Level 2; accepted.
- A second return for live demonstration only if a legitimate period is open. Opening a future period early, as was done yesterday, needs your yes.

### 7. Prudential supervision
- Open the company's supervisory profile and confirm which indicators populate from the accepted return.
- Record one risk, an examination, a finding and a corrective action through the supervision screens. No banking capital or liquidity ratios.
- Anything that needs configuration not present for Real Estate is listed for your decision, not added silently.

### 8. AML/CFT (your limited exception, this company only)
- First check: does the company have an applicable AML/CFT perimeter record and does the existing methodology cover Real Estate? If either needs a global configuration or code change, I stop and ask, as you instructed.
- Then, through the screens: entity profile and compliance officer, assessment answered and calculated by the existing engine, review and approval by separate people, an examination, a finding and remediation.
- Two customer scenarios (a standard purchase with satisfactory due diligence; a higher-risk purchase needing enhanced due diligence) are recorded where the system has a place for them. If there is no customer-level record, they are carried as assessment evidence and examination findings and reported as such.
- No external screening, no suspicious transaction report submitted, no existing AML record touched.

### 9. Reports, registers and dashboards
- Open every relevant report as staff; check the company appears, filters and exports work, and counts match the records.
- Record confirmed defects and missing reports, including the registers named in the brief. Obtain separate approval before any code change; AML/CFT code or global configuration changes always require separate approval.

### 10. Entity 360 and integrity
- Walk every Entity 360 tab after a fresh sign-in; confirm one institution record, no duplicates or orphaned records, and the same figures across returns, supervision and reports.

### 11. Deliverables
- A 20–25 minute script in the brief's sequence with verified paths, roles, record references, steps, expected results, regulator benefits and likely questions.
- Report inventory and a readiness matrix (READY / PARTIAL / BLOCKED) with evidence.
- The internal record inventory with cleanup instructions, kept out of the app.

## What I will stop and ask about
- Any code or global configuration change touching AML/CFT.
- Any database change beyond test-identity registration.
- Opening a reporting period early.
- Changing the Fit & Proper declaration.
- Any step where the only way forward would bypass an approval gate.

## Honest limits
- This is several days of normal work compressed into hours. Sections 2–6 are the realistic core; 7–9 depend on what the system already supports for Real Estate and may end PARTIAL.
- Apex is the presentation regulator by your confirmed choice; Montserrat business details must not be presented as proof of Montserrat regulatory approval.

## Technical details
- Staff steps use the existing registered test personas (Certification Super Admin, System Administrator) with separate people for maker and checker; no replacement accounts.
- All positive journeys run in the browser; database access is read-back only.
- Evidence under `.lovable/reviews/demo/emerald-isle-2026-12-18/`; tracker baseline of 369 cases unchanged.
- Form changes go through Form Management versioning; other sectors and started applications keep their versions.
