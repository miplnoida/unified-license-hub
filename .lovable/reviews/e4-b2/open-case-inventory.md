# Open case inventory - 2 Dec 2026

Source: `OLRAS_Master_Certification-E3.xlsx`, sheet Test Cases (369 unique IDs). Open = Not tested 236 + Partial 26 + Blocked 8 = 270. PASS 75 and Frozen 24 (module 11) are not listed. The same list is the workbook sheet "Open Case Inventory".

## 01 Configuration & master data - group 1 - 14 open (Not tested 14)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts)

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T01-01-B | Sectors, subsectors, categories and regulators | Negative / exception | Configuration maker; approver | Not tested |  |
| T01-02-A | Licence types and eligibility | Positive | Configuration maker; approver | Not tested |  |
| T01-02-B | Licence types and eligibility | Negative / exception | Configuration maker; approver | Not tested |  |
| T01-02-C | Licence types and eligibility | Integration / persistence | Configuration maker; approver | Not tested |  |
| T01-03-B | Form studio | Negative / exception | Configuration maker; approver | Not tested |  |
| T01-04-A | Policy governance | Positive | Configuration maker; approver | Not tested |  |
| T01-04-B | Policy governance | Negative / exception | Configuration maker; approver | Not tested |  |
| T01-04-C | Policy governance | Integration / persistence | Configuration maker; approver | Not tested |  |
| T01-05-A | Workflow configuration | Positive | Configuration maker; approver | Not tested |  |
| T01-05-B | Workflow configuration | Negative / exception | Configuration maker; approver | Not tested |  |
| T01-05-C | Workflow configuration | Integration / persistence | Configuration maker; approver | Not tested |  |
| T01-06-A | Fee and calendar configuration | Positive | Configuration maker; approver | Not tested |  |
| T01-06-B | Fee and calendar configuration | Negative / exception | Configuration maker; approver | Not tested |  |
| T01-06-C | Fee and calendar configuration | Integration / persistence | Configuration maker; approver | Not tested |  |

## 02 Identity, access & organisation - group 1 - 13 open (Not tested 13)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts); refusal tests for DEF-E4-01/02 need a non-administrator QA session

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T02-01-C | Account registration and OTP | Integration / persistence | Applicant; primary user; security administrator; reviewer | Not tested |  |
| T02-02-A | Entity access request | Positive | Applicant; primary user; security administrator; reviewer | Not tested |  |
| T02-02-B | Entity access request | Negative / exception | Applicant; primary user; security administrator; reviewer | Not tested |  |
| T02-02-C | Entity access request | Integration / persistence | Applicant; primary user; security administrator; reviewer | Not tested |  |
| T02-03-A | Primary user handover | Positive | Applicant; primary user; security administrator; reviewer | Not tested |  |
| T02-03-B | Primary user handover | Negative / exception | Applicant; primary user; security administrator; reviewer | Not tested |  |
| T02-03-C | Primary user handover | Integration / persistence | Applicant; primary user; security administrator; reviewer | Not tested |  |
| T02-04-A | Secondary users | Positive | Applicant; primary user; security administrator; reviewer | Not tested |  |
| T02-04-B | Secondary users | Negative / exception | Applicant; primary user; security administrator; reviewer | Not tested |  |
| T02-04-C | Secondary users | Integration / persistence | Applicant; primary user; security administrator; reviewer | Not tested |  |
| T02-05-C | Staff roles and scope | Integration / persistence | Applicant; primary user; security administrator; reviewer | Not tested |  |
| T02-06-B | Session and recovery | Negative / exception | Applicant; primary user; security administrator; reviewer | PASS (EV-E4-09) |  |
| T02-06-C | Session and recovery | Integration / persistence | Applicant; primary user; security administrator; reviewer | Not tested |  |

## 03 Registration & Entity 360 - group 2 - 15 open (Not tested 15)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts); Institution B (QA-B1) and C (QA-B2, owner creates QA-B2)

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T03-01-B | New institution registration | Negative / exception | Applicant; registration officer; registry reviewer | Not tested |  |
| T03-01-C | New institution registration | Integration / persistence | Applicant; registration officer; registry reviewer | Not tested |  |
| T03-02-A | Existing entity matching | Positive | Applicant; registration officer; registry reviewer | Not tested |  |
| T03-02-B | Existing entity matching | Negative / exception | Applicant; registration officer; registry reviewer | Not tested |  |
| T03-02-C | Existing entity matching | Integration / persistence | Applicant; registration officer; registry reviewer | Not tested |  |
| T03-03-A | Entity change management | Positive | Applicant; registration officer; registry reviewer | Not tested |  |
| T03-03-B | Entity change management | Negative / exception | Applicant; registration officer; registry reviewer | Not tested |  |
| T03-03-C | Entity change management | Integration / persistence | Applicant; registration officer; registry reviewer | Not tested |  |
| T03-04-A | Persons and parties | Positive | Applicant; registration officer; registry reviewer | Not tested |  |
| T03-04-B | Persons and parties | Negative / exception | Applicant; registration officer; registry reviewer | Not tested |  |
| T03-04-C | Persons and parties | Integration / persistence | Applicant; registration officer; registry reviewer | Not tested |  |
| T03-05-A | Ownership and group network | Positive | Applicant; registration officer; registry reviewer | Not tested |  |
| T03-05-B | Ownership and group network | Negative / exception | Applicant; registration officer; registry reviewer | Not tested |  |
| T03-05-C | Ownership and group network | Integration / persistence | Applicant; registration officer; registry reviewer | Not tested |  |
| T03-06-B | Entity dossier | Negative / exception | Applicant; registration officer; registry reviewer | Not tested |  |

## 04 Pre-licensing & new licence - group 2 - 12 open (Not tested 11, Partial 1)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts); Institution B/C applications

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T04-01-B | Service discovery and draft | Negative / exception | Applicant; licensing officer; supervisor; decision authority | Not tested |  |
| T04-01-C | Service discovery and draft | Integration / persistence | Applicant; licensing officer; supervisor; decision authority | Not tested |  |
| T04-02-B | Application submission | Negative / exception | Applicant; licensing officer; supervisor; decision authority | Not tested |  |
| T04-03-B | Scrutiny and correction | Negative / exception | Applicant; licensing officer; supervisor; decision authority | Not tested |  |
| T04-04-C | Assessment and recommendation | Integration / persistence | Applicant; licensing officer; supervisor; decision authority | Not tested |  |
| T04-05-A | Decision and issuance | Positive | Applicant; licensing officer; supervisor; decision authority | Partial | DEF-E3-26 |
| T04-06-A | Negative disposition | Positive | Applicant; licensing officer; supervisor; decision authority | Not tested |  |
| T04-06-B | Negative disposition | Negative / exception | Applicant; licensing officer; supervisor; decision authority | Not tested |  |
| T04-06-C | Negative disposition | Integration / persistence | Applicant; licensing officer; supervisor; decision authority | Not tested |  |
| T04-07-A | Licence application AI | Positive | Applicant; licensing officer; supervisor; decision authority | Not tested |  |
| T04-07-B | Licence application AI | Negative / exception | Applicant; licensing officer; supervisor; decision authority | Not tested |  |
| T04-07-C | Licence application AI | Integration / persistence | Applicant; licensing officer; supervisor; decision authority | Not tested |  |

## 05 Fit & Proper - group 3 - 13 open (Partial 2, Not tested 10, Blocked 1)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts); committee/determination blocked by DEF-E3-56

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T05-01-A | Case initiation | Positive | Entity signatory; individual; assessor; committee | Partial | DEF-E3-49 |
| T05-01-C | Case initiation | Integration / persistence | Entity signatory; individual; assessor; committee | Not tested |  |
| T05-03-A | Due diligence | Positive | Entity signatory; individual; assessor; committee | Partial |  |
| T05-03-B | Due diligence | Negative / exception | Entity signatory; individual; assessor; committee | Not tested |  |
| T05-03-C | Due diligence | Integration / persistence | Entity signatory; individual; assessor; committee | Not tested |  |
| T05-04-A | Committee and decision | Positive | Entity signatory; individual; assessor; committee | Blocked | DEF-E3-56 |
| T05-04-C | Committee and decision | Integration / persistence | Entity signatory; individual; assessor; committee | Not tested |  |
| T05-05-A | Conditions and reassessment | Positive | Entity signatory; individual; assessor; committee | Not tested |  |
| T05-05-B | Conditions and reassessment | Negative / exception | Entity signatory; individual; assessor; committee | Not tested |  |
| T05-05-C | Conditions and reassessment | Integration / persistence | Entity signatory; individual; assessor; committee | Not tested |  |
| T05-06-A | Register synchronization | Positive | Entity signatory; individual; assessor; committee | Not tested |  |
| T05-06-B | Register synchronization | Negative / exception | Entity signatory; individual; assessor; committee | Not tested |  |
| T05-06-C | Register synchronization | Integration / persistence | Entity signatory; individual; assessor; committee | Not tested |  |

## 06 Licence lifecycle & post-licensing - group 3 - 17 open (Partial 4, Not tested 13)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts); licensee portal Primary User (DEF-E3-80/51)

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T06-01-A | Renewal | Positive | Primary user; licensing officer; reviewer; finance | Partial | DEF-E3-17, DEF-E3-27 |
| T06-01-B | Renewal | Negative / exception | Primary user; licensing officer; reviewer; finance | Not tested |  |
| T06-03-A | Ownership and key-person change | Positive | Primary user; licensing officer; reviewer; finance | Not tested |  |
| T06-03-B | Ownership and key-person change | Negative / exception | Primary user; licensing officer; reviewer; finance | Not tested |  |
| T06-03-C | Ownership and key-person change | Integration / persistence | Primary user; licensing officer; reviewer; finance | Not tested |  |
| T06-04-A | Branch and business changes | Positive | Primary user; licensing officer; reviewer; finance | Not tested |  |
| T06-04-B | Branch and business changes | Negative / exception | Primary user; licensing officer; reviewer; finance | Not tested |  |
| T06-04-C | Branch and business changes | Integration / persistence | Primary user; licensing officer; reviewer; finance | Not tested |  |
| T06-05-A | Surrender and cancellation | Positive | Primary user; licensing officer; reviewer; finance | Not tested |  |
| T06-05-B | Surrender and cancellation | Negative / exception | Primary user; licensing officer; reviewer; finance | Not tested |  |
| T06-05-C | Surrender and cancellation | Integration / persistence | Primary user; licensing officer; reviewer; finance | Not tested |  |
| T06-06-A | Suspension and reinstatement | Positive | Primary user; licensing officer; reviewer; finance | Partial | DEF-E3-70, DEF-E3-71 |
| T06-06-B | Suspension and reinstatement | Negative / exception | Primary user; licensing officer; reviewer; finance | Partial | DEF-E3-74 |
| T06-07-A | Expiry and revocation | Positive | Primary user; licensing officer; reviewer; finance | Not tested |  |
| T06-07-B | Expiry and revocation | Negative / exception | Primary user; licensing officer; reviewer; finance | Not tested |  |
| T06-07-C | Expiry and revocation | Integration / persistence | Primary user; licensing officer; reviewer; finance | Not tested |  |
| T06-08-C | Appeals | Integration / persistence | Primary user; licensing officer; reviewer; finance | Partial | DEF-E3-33 |

## 07 Licensee portal & public services - group 3 - 18 open (Not tested 16, Blocked 1, Partial 1)

Entry dependency: Licensee portal Primary User (DEF-E3-80/51); public cases need no sign-in

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T07-02-A | Service catalogue | Positive | Public visitor; pre-licensee; primary/secondary user | Partial (EV-E4-09) |  |
| T07-02-B | Service catalogue | Negative / exception | Public visitor; pre-licensee; primary/secondary user | PASS (EV-E4-09) |  |
| T07-02-C | Service catalogue | Integration / persistence | Public visitor; pre-licensee; primary/secondary user | Partial (EV-E4-09) |  |
| T07-03-A | Membership and access letter | Positive | Public visitor; pre-licensee; primary/secondary user | Blocked | DEF-E3-80, DEF-E3-51 |
| T07-03-B | Membership and access letter | Negative / exception | Public visitor; pre-licensee; primary/secondary user | Not tested |  |
| T07-03-C | Membership and access letter | Integration / persistence | Public visitor; pre-licensee; primary/secondary user | Not tested |  |
| T07-04-A | Delegated preparation and signing | Positive | Public visitor; pre-licensee; primary/secondary user | Not tested |  |
| T07-04-B | Delegated preparation and signing | Negative / exception | Public visitor; pre-licensee; primary/secondary user | Not tested |  |
| T07-04-C | Delegated preparation and signing | Integration / persistence | Public visitor; pre-licensee; primary/secondary user | Not tested |  |
| T07-05-A | Entity deadlines and F&P workspace | Positive | Public visitor; pre-licensee; primary/secondary user | Not tested |  |
| T07-05-B | Entity deadlines and F&P workspace | Negative / exception | Public visitor; pre-licensee; primary/secondary user | Not tested |  |
| T07-05-C | Entity deadlines and F&P workspace | Integration / persistence | Public visitor; pre-licensee; primary/secondary user | Not tested |  |
| T07-06-A | Examination and enforcement response | Positive | Public visitor; pre-licensee; primary/secondary user | Not tested |  |
| T07-06-B | Examination and enforcement response | Negative / exception | Public visitor; pre-licensee; primary/secondary user | Not tested |  |
| T07-06-C | Examination and enforcement response | Integration / persistence | Public visitor; pre-licensee; primary/secondary user | Not tested |  |
| T07-07-A | Cross-entity and pre-licence boundary | Positive | Public visitor; pre-licensee; primary/secondary user | Not tested |  |
| T07-07-B | Cross-entity and pre-licence boundary | Negative / exception | Public visitor; pre-licensee; primary/secondary user | Partial | DEF-E3-80 |
| T07-07-C | Cross-entity and pre-licence boundary | Integration / persistence | Public visitor; pre-licensee; primary/secondary user | Not tested |  |

## 08 Fees, payments & reconciliation - group 3 - 15 open (Partial 3, Not tested 12)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts); simulated payment only, no real payment

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T08-01-A | Fee assessment | Positive | Applicant; finance maker; reviewer | Partial |  |
| T08-01-B | Fee assessment | Negative / exception | Applicant; finance maker; reviewer | Not tested |  |
| T08-01-C | Fee assessment | Integration / persistence | Applicant; finance maker; reviewer | Not tested |  |
| T08-02-A | Payment receipt | Positive | Applicant; finance maker; reviewer | Partial | DEF-E3-82 |
| T08-02-B | Payment receipt | Negative / exception | Applicant; finance maker; reviewer | Partial |  |
| T08-02-C | Payment receipt | Integration / persistence | Applicant; finance maker; reviewer | Not tested |  |
| T08-03-A | Reconciliation | Positive | Applicant; finance maker; reviewer | Not tested |  |
| T08-03-B | Reconciliation | Negative / exception | Applicant; finance maker; reviewer | Not tested |  |
| T08-03-C | Reconciliation | Integration / persistence | Applicant; finance maker; reviewer | Not tested |  |
| T08-04-A | Waiver and refund | Positive | Applicant; finance maker; reviewer | Not tested |  |
| T08-04-B | Waiver and refund | Negative / exception | Applicant; finance maker; reviewer | Not tested |  |
| T08-04-C | Waiver and refund | Integration / persistence | Applicant; finance maker; reviewer | Not tested |  |
| T08-05-A | Arrears and multi-currency | Positive | Applicant; finance maker; reviewer | Not tested |  |
| T08-05-B | Arrears and multi-currency | Negative / exception | Applicant; finance maker; reviewer | Not tested |  |
| T08-05-C | Arrears and multi-currency | Integration / persistence | Applicant; finance maker; reviewer | Not tested |  |

## 09 Returns & regulatory obligations - group 4 - 20 open (Not tested 18, Blocked 2)

Entry dependency: Licensee portal Primary User (DEF-E3-80/51); return rules for the QA sector (DEF-E3-48)

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T09-01-A | Return configuration | Positive | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-01-B | Return configuration | Negative / exception | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-01-C | Return configuration | Integration / persistence | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-02-A | Obligation generation | Positive | Returns admin; entity preparer/signatory; reviewer | Blocked | DEF-E3-48 |
| T09-02-C | Obligation generation | Integration / persistence | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-03-A | Submission | Positive | Returns admin; entity preparer/signatory; reviewer | Blocked | DEF-E3-80, DEF-E3-51 |
| T09-03-B | Submission | Negative / exception | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-03-C | Submission | Integration / persistence | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-04-A | Correction and comments | Positive | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-04-B | Correction and comments | Negative / exception | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-04-C | Correction and comments | Integration / persistence | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-05-A | Late and missing returns | Positive | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-05-B | Late and missing returns | Negative / exception | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-05-C | Late and missing returns | Integration / persistence | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-06-A | Amendments and exemptions | Positive | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-06-B | Amendments and exemptions | Negative / exception | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-06-C | Amendments and exemptions | Integration / persistence | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-07-A | Data mapping and metrics | Positive | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-07-B | Data mapping and metrics | Negative / exception | Returns admin; entity preparer/signatory; reviewer | Not tested |  |
| T09-07-C | Data mapping and metrics | Integration / persistence | Returns admin; entity preparer/signatory; reviewer | Not tested |  |

## 10 Prudential supervision - group 4 - 20 open (Not tested 18, Partial 2)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts)

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T10-01-A | Ratio and threshold configuration | Positive | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-01-B | Ratio and threshold configuration | Negative / exception | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-01-C | Ratio and threshold configuration | Integration / persistence | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-02-A | Financial risk assessment | Positive | Prudential analyst; reviewer; supervisor | Partial | DEF-E3-42 |
| T10-02-C | Financial risk assessment | Integration / persistence | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-03-A | Breach detection | Positive | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-03-B | Breach detection | Negative / exception | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-03-C | Breach detection | Integration / persistence | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-04-A | Group supervision | Positive | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-04-B | Group supervision | Negative / exception | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-04-C | Group supervision | Integration / persistence | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-05-A | Stress and scenario analysis | Positive | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-05-B | Stress and scenario analysis | Negative / exception | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-05-C | Stress and scenario analysis | Integration / persistence | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-06-A | Payment systems/PFMI | Positive | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-06-B | Payment systems/PFMI | Negative / exception | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-06-C | Payment systems/PFMI | Integration / persistence | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-07-A | Prudential plan and follow-up | Positive | Prudential analyst; reviewer; supervisor | Partial | DEF-E3-44 |
| T10-07-B | Prudential plan and follow-up | Negative / exception | Prudential analyst; reviewer; supervisor | Not tested |  |
| T10-07-C | Prudential plan and follow-up | Integration / persistence | Prudential analyst; reviewer; supervisor | Not tested |  |

## 12 Supervisory planning & thematic reviews - group 4 - 15 open (Blocked 1, Partial 1, Not tested 13)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts); plan creation blocked by DEF-E3-81

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T12-01-A | Risk-based annual plan | Positive | Supervisor; analyst; examination manager | Blocked | DEF-E3-81 |
| T12-01-B | Risk-based annual plan | Negative / exception | Supervisor; analyst; examination manager | Partial | DEF-E3-83 |
| T12-01-C | Risk-based annual plan | Integration / persistence | Supervisor; analyst; examination manager | Not tested |  |
| T12-02-A | Off-site review | Positive | Supervisor; analyst; examination manager | Not tested |  |
| T12-02-B | Off-site review | Negative / exception | Supervisor; analyst; examination manager | Not tested |  |
| T12-02-C | Off-site review | Integration / persistence | Supervisor; analyst; examination manager | Not tested |  |
| T12-03-A | Thematic programme | Positive | Supervisor; analyst; examination manager | Not tested |  |
| T12-03-B | Thematic programme | Negative / exception | Supervisor; analyst; examination manager | Not tested |  |
| T12-03-C | Thematic programme | Integration / persistence | Supervisor; analyst; examination manager | Not tested |  |
| T12-04-A | Plan changes | Positive | Supervisor; analyst; examination manager | Not tested |  |
| T12-04-B | Plan changes | Negative / exception | Supervisor; analyst; examination manager | Not tested |  |
| T12-04-C | Plan changes | Integration / persistence | Supervisor; analyst; examination manager | Not tested |  |
| T12-05-A | Calendar and follow-up | Positive | Supervisor; analyst; examination manager | Not tested |  |
| T12-05-B | Calendar and follow-up | Negative / exception | Supervisor; analyst; examination manager | Not tested |  |
| T12-05-C | Calendar and follow-up | Integration / persistence | Supervisor; analyst; examination manager | Not tested |  |

## 13 Examination & inspection - group 4 - 11 open (Partial 5, Not tested 6)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts)

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T13-01-A | Initiation and scope | Positive | Exam lead; team; entity representative; reviewer | Partial | DEF-E3-55 |
| T13-02-A | Team and work programme | Positive | Exam lead; team; entity representative; reviewer | Partial | DEF-E3-54, DEF-E3-64 |
| T13-02-C | Team and work programme | Integration / persistence | Exam lead; team; entity representative; reviewer | Not tested |  |
| T13-03-A | Evidence request and response | Positive | Exam lead; team; entity representative; reviewer | Partial | DEF-E3-51 |
| T13-03-B | Evidence request and response | Negative / exception | Exam lead; team; entity representative; reviewer | Not tested |  |
| T13-03-C | Evidence request and response | Integration / persistence | Exam lead; team; entity representative; reviewer | Not tested |  |
| T13-05-B | Exit meeting and response | Negative / exception | Exam lead; team; entity representative; reviewer | Not tested |  |
| T13-05-C | Exit meeting and response | Integration / persistence | Exam lead; team; entity representative; reviewer | Not tested |  |
| T13-06-A | Closure | Positive | Exam lead; team; entity representative; reviewer | Partial | DEF-E3-60, DEF-E3-62 |
| T13-06-B | Closure | Negative / exception | Exam lead; team; entity representative; reviewer | Partial | DEF-E3-60, DEF-E3-62 |
| T13-06-C | Closure | Integration / persistence | Exam lead; team; entity representative; reviewer | Not tested |  |

## 14 Findings, remediation & actions - group 4 - 12 open (Not tested 9, Partial 3)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts)

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T14-01-B | Finding creation | Negative / exception | Officer; entity compliance user; reviewer | Not tested |  |
| T14-02-A | Action issuance | Positive | Officer; entity compliance user; reviewer | Partial | DEF-E3-58, DEF-E3-51 |
| T14-02-C | Action issuance | Integration / persistence | Officer; entity compliance user; reviewer | Not tested |  |
| T14-03-A | Remediation response | Positive | Officer; entity compliance user; reviewer | Partial | DEF-E3-51, DEF-E3-53 |
| T14-03-C | Remediation response | Integration / persistence | Officer; entity compliance user; reviewer | Not tested |  |
| T14-04-A | Verification and closure | Positive | Officer; entity compliance user; reviewer | Partial | DEF-E3-59 |
| T14-05-A | SLA and escalation | Positive | Officer; entity compliance user; reviewer | Not tested |  |
| T14-05-B | SLA and escalation | Negative / exception | Officer; entity compliance user; reviewer | Not tested |  |
| T14-05-C | SLA and escalation | Integration / persistence | Officer; entity compliance user; reviewer | Not tested |  |
| T14-06-A | Repeat and ineffective action | Positive | Officer; entity compliance user; reviewer | Not tested |  |
| T14-06-B | Repeat and ineffective action | Negative / exception | Officer; entity compliance user; reviewer | Not tested |  |
| T14-06-C | Repeat and ineffective action | Integration / persistence | Officer; entity compliance user; reviewer | Not tested |  |

## 15 Complaints, investigations & enforcement - group 5 - 14 open (Not tested 12, Blocked 1, Partial 1)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts)

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T15-01-B | Public complaint intake | Negative / exception | Complainant; conduct officer; investigator; legal; authority | Not tested |  |
| T15-01-C | Public complaint intake | Integration / persistence | Complainant; conduct officer; investigator; legal; authority | Not tested |  |
| T15-03-A | Complaint response and redress | Positive | Complainant; conduct officer; investigator; legal; authority | Not tested |  |
| T15-03-B | Complaint response and redress | Negative / exception | Complainant; conduct officer; investigator; legal; authority | Not tested |  |
| T15-03-C | Complaint response and redress | Integration / persistence | Complainant; conduct officer; investigator; legal; authority | Not tested |  |
| T15-04-A | Conduct risk and investigation | Positive | Complainant; conduct officer; investigator; legal; authority | Blocked | DEF-E3-67 |
| T15-04-B | Conduct risk and investigation | Negative / exception | Complainant; conduct officer; investigator; legal; authority | Not tested |  |
| T15-04-C | Conduct risk and investigation | Integration / persistence | Complainant; conduct officer; investigator; legal; authority | Not tested |  |
| T15-06-C | Representation and decision | Integration / persistence | Complainant; conduct officer; investigator; legal; authority | Not tested |  |
| T15-07-A | Appeal and review | Positive | Complainant; conduct officer; investigator; legal; authority | Not tested |  |
| T15-07-B | Appeal and review | Negative / exception | Complainant; conduct officer; investigator; legal; authority | Not tested |  |
| T15-07-C | Appeal and review | Integration / persistence | Complainant; conduct officer; investigator; legal; authority | Not tested |  |
| T15-08-A | Sanction monitoring and publication | Positive | Complainant; conduct officer; investigator; legal; authority | Partial | DEF-E3-63 |
| T15-08-C | Sanction monitoring and publication | Integration / persistence | Complainant; conduct officer; investigator; legal; authority | Not tested |  |

## 16 Correspondence, notifications & SLA - group 6 - 14 open (Partial 1, Not tested 13)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts)

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T16-01-C | Inbound correspondence | Integration / persistence | Officer; entity user; communications admin | Partial | DEF-E3-46b, DEF-E3-84 |
| T16-02-A | RFI thread | Positive | Officer; entity user; communications admin | Not tested |  |
| T16-02-B | RFI thread | Negative / exception | Officer; entity user; communications admin | Not tested |  |
| T16-02-C | RFI thread | Integration / persistence | Officer; entity user; communications admin | Not tested |  |
| T16-03-A | Templates and letters | Positive | Officer; entity user; communications admin | Not tested |  |
| T16-03-B | Templates and letters | Negative / exception | Officer; entity user; communications admin | Not tested |  |
| T16-03-C | Templates and letters | Integration / persistence | Officer; entity user; communications admin | Not tested |  |
| T16-04-A | Delivery and bounce | Positive | Officer; entity user; communications admin | Not tested |  |
| T16-04-B | Delivery and bounce | Negative / exception | Officer; entity user; communications admin | Not tested |  |
| T16-04-C | Delivery and bounce | Integration / persistence | Officer; entity user; communications admin | Not tested |  |
| T16-05-A | SLA and escalation | Positive | Officer; entity user; communications admin | Not tested |  |
| T16-05-B | SLA and escalation | Negative / exception | Officer; entity user; communications admin | Not tested |  |
| T16-05-C | SLA and escalation | Integration / persistence | Officer; entity user; communications admin | Not tested |  |
| T16-06-C | Preferences and notification health | Integration / persistence | Officer; entity user; communications admin | Not tested |  |

## 17 Documents & evidence platform - group 6 - 13 open (Blocked 2, Not tested 11)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts); real scanning service (DEF-E3-53); document permissions (DEF-E3-45)

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T17-01-A | Upload and scanning | Positive | Applicant; staff; records administrator | Blocked | DEF-E3-53 |
| T17-01-C | Upload and scanning | Integration / persistence | Applicant; staff; records administrator | Not tested |  |
| T17-02-A | Version and metadata | Positive | Applicant; staff; records administrator | Not tested |  |
| T17-02-B | Version and metadata | Negative / exception | Applicant; staff; records administrator | Not tested |  |
| T17-02-C | Version and metadata | Integration / persistence | Applicant; staff; records administrator | Not tested |  |
| T17-03-A | Scope and search | Positive | Applicant; staff; records administrator | Blocked | DEF-E3-45 |
| T17-03-C | Scope and search | Integration / persistence | Applicant; staff; records administrator | Not tested |  |
| T17-04-A | Retention and legal hold | Positive | Applicant; staff; records administrator | Not tested |  |
| T17-04-B | Retention and legal hold | Negative / exception | Applicant; staff; records administrator | Not tested |  |
| T17-04-C | Retention and legal hold | Integration / persistence | Applicant; staff; records administrator | Not tested |  |
| T17-05-A | Provider resilience | Positive | Applicant; staff; records administrator | Not tested |  |
| T17-05-B | Provider resilience | Negative / exception | Applicant; staff; records administrator | Not tested |  |
| T17-05-C | Provider resilience | Integration / persistence | Applicant; staff; records administrator | Not tested |  |

## 18 Dashboards, reports & intelligence - group 6 - 14 open (Not tested 13, Partial 1)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts)

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T18-01-A | Operational dashboard | Positive | Officer; management; report admin; auditor | Not tested |  |
| T18-01-B | Operational dashboard | Negative / exception | Officer; management; report admin; auditor | Not tested |  |
| T18-01-C | Operational dashboard | Integration / persistence | Officer; management; report admin; auditor | Not tested |  |
| T18-03-A | Scheduled reports | Positive | Officer; management; report admin; auditor | Not tested |  |
| T18-03-B | Scheduled reports | Negative / exception | Officer; management; report admin; auditor | Not tested |  |
| T18-03-C | Scheduled reports | Integration / persistence | Officer; management; report admin; auditor | Not tested |  |
| T18-04-A | Executive AI briefing | Positive | Officer; management; report admin; auditor | Not tested |  |
| T18-04-B | Executive AI briefing | Negative / exception | Officer; management; report admin; auditor | Not tested |  |
| T18-04-C | Executive AI briefing | Integration / persistence | Officer; management; report admin; auditor | Not tested |  |
| T18-05-A | Risk portfolio and trends | Positive | Officer; management; report admin; auditor | Not tested |  |
| T18-05-B | Risk portfolio and trends | Negative / exception | Officer; management; report admin; auditor | Not tested |  |
| T18-05-C | Risk portfolio and trends | Integration / persistence | Officer; management; report admin; auditor | Not tested |  |
| T18-06-A | Ad hoc exports and branding | Positive | Officer; management; report admin; auditor | Partial | DEF-E3-73 |
| T18-06-B | Ad hoc exports and branding | Negative / exception | Officer; management; report admin; auditor | Not tested |  |

## 19 Workflow, assignment & platform operations - group 1 - 20 open (Partial 1, Not tested 19)

Entry dependency: QA staff sign-in (owner reset of the four existing QA accounts)

| Test ID | Capability | Scenario | Roles | Status | Gap |
|---|---|---|---|---|---|
| T19-01-A | My Work and assignment | Positive | Officer; supervisor; administrator; auditor | Partial | DEF-E3-68, DEF-E3-69 |
| T19-01-B | My Work and assignment | Negative / exception | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-01-C | My Work and assignment | Integration / persistence | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-03-A | Package entitlement | Positive | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-03-C | Package entitlement | Integration / persistence | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-04-A | Audit and monitoring | Positive | Officer; supervisor; administrator; auditor | Partial (EV-E4-10) |  |
| T19-04-B | Audit and monitoring | Negative / exception | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-04-C | Audit and monitoring | Integration / persistence | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-05-A | Integration and retry | Positive | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-05-B | Integration and retry | Negative / exception | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-05-C | Integration and retry | Integration / persistence | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-06-A | Backup and recovery | Positive | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-06-B | Backup and recovery | Negative / exception | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-06-C | Backup and recovery | Integration / persistence | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-07-A | Performance and accessibility | Positive | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-07-B | Performance and accessibility | Negative / exception | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-07-C | Performance and accessibility | Integration / persistence | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-08-A | Migration and cutover | Positive | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-08-B | Migration and cutover | Negative / exception | Officer; supervisor; administrator; auditor | Not tested |  |
| T19-08-C | Migration and cutover | Integration / persistence | Officer; supervisor; administrator; auditor | Not tested |  |
