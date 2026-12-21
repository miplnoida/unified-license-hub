import { supabase } from '@/integrations/supabase/client';

/**
 * Governed Fit & Proper operations.
 *
 * Every regulatory decision and canonical F&P state change goes through a
 * database operation that checks the caller's permission, validates the
 * business state, and writes exactly ONE authoritative audit entry inside the
 * same transaction. Screens must never write to the F&P canonical stores
 * (fp_assessments, fp_findings, fp_determinations, fp_conditions,
 * fp_condition_evidence, fp_committees, fp_committee_members,
 * fp_committee_votes, fp_monitoring_events) directly — direct DML is revoked.
 *
 * Do NOT add client-side audit calls around these helpers: the operation
 * already logged the event, and a second client write would double-count the
 * regulatory record.
 */

async function call<T = unknown>(fn: string, args: Record<string, unknown>): Promise<T> {
  const { data, error } = await (supabase.rpc as any)(fn, args);
  if (error) throw new Error(error.message);
  return data as T;
}

/* ---------------------------------------------------------------- assessments */

export interface FpAssessmentInitiateInput {
  individualId: string;
  assessmentType: string;
  declarationData?: Record<string, unknown> | null;
  roleId?: string | null;
  licenseeId?: string | null;
  regulatorId?: string | null;
}

export const fpAssessmentInitiate = (i: FpAssessmentInitiateInput) =>
  call<{ id: string }>('fp_assessment_initiate', {
    _individual_id: i.individualId,
    _assessment_type: i.assessmentType,
    _declaration_data: i.declarationData ?? {},
    _role_id: i.roleId ?? null,
    _licensee_id: i.licenseeId ?? null,
    _regulator_id: i.regulatorId ?? null,
  });

/**
 * Starts an initial assessment tied to a licence application. The server
 * creates the case and the application link together, so the licensing
 * approval check can never miss a case the officer believed was linked.
 */
export const fpAssessmentInitiateForApplication = (i: {
  individualId: string;
  applicationRef: string;
  declarationData?: Record<string, unknown>;
  roleId?: string | null;
  licenseeId?: string | null;
}) =>
  call<{ id: string; application_id: string }>('fp_assessment_initiate_for_application', {
    _individual_id: i.individualId,
    _application_ref: i.applicationRef,
    _declaration_data: i.declarationData ?? {},
    _role_id: i.roleId ?? null,
    _licensee_id: i.licenseeId ?? null,
  });

export const fpAssessmentSetStatus = (
  assessmentId: string,
  status: string,
  note?: string | null,
) =>
  call('fp_assessment_set_status', {
    _assessment_id: assessmentId,
    _status: status,
    _note: note ?? null,
  });

export const fpAssessmentAssignCommittee = (assessmentId: string, committeeId: string) =>
  call('fp_assessment_assign_committee', {
    _assessment_id: assessmentId,
    _committee_id: committeeId,
  });

export const fpAssessmentSavePq = (
  assessmentId: string,
  declarationData: Record<string, unknown>,
  submit: boolean,
  formResponseId?: string | null,
  amendmentReason?: string | null,
) =>
  call('fp_assessment_save_pq', {
    _assessment_id: assessmentId,
    _declaration_data: declarationData,
    _submit: submit,
    _form_response_id: formResponseId ?? null,
    _amendment_reason: amendmentReason ?? null,
  });

export const fpRequestPqAmendment = (assessmentId: string, reason: string) =>
  call('fp_request_pq_amendment', { _assessment_id: assessmentId, _reason: reason });

/* ------------------------------------------------------------------- findings */

export type FpFindingDisposition =
  | 'true_positive'
  | 'false_positive'
  | 'confirmed'
  | 'cleared'
  | 'dismissed'
  | 'needs_review';

/** Formal disposition of a screening finding. 'needs_review' sends it back without resolving it. */
export const fpFindingDisposition = (
  findingId: string,
  status: FpFindingDisposition,
  reason: string,
  rawPayload?: Record<string, unknown> | null,
) =>
  call('fp_finding_disposition', {
    _finding_id: findingId,
    _resolution_status: status,
    _reason: reason,
    _raw_payload: rawPayload ?? null,
  });

/** Override the screening engine's verdict on an open finding (or restore it). */
export const fpFindingSetFalsePositive = (
  findingId: string,
  isFalsePositive: boolean,
  justification?: string | null,
) =>
  call('fp_finding_set_false_positive', {
    _finding_id: findingId,
    _is_false_positive: isFalsePositive,
    _justification: justification ?? null,
  });

export const fpFindingEscalate = (findingId: string, note: string) =>
  call('fp_finding_escalate', { _finding_id: findingId, _note: note });

export const fpFindingAssign = (findingId: string, assignee: string | null) =>
  call('fp_finding_assign', { _finding_id: findingId, _assignee: assignee });

/** Draft analyst note — working paper, not supervisory state. */
export const fpFindingSaveNote = (findingId: string, note: string) =>
  call('fp_finding_save_note', { _finding_id: findingId, _note: note });

/** Replaces the finding's evidence array with `evidenceUrls` (read-modify-write in the caller). */
export const fpFindingSetEvidence = (
  findingId: string,
  evidenceUrls: unknown[],
  clearLegacy = false,
) =>
  call('fp_finding_set_evidence', {
    _finding_id: findingId,
    _evidence_urls: evidenceUrls,
    _clear_legacy: clearLegacy,
  });

/* ------------------------------------------------------------- determinations */

export interface FpDeterminationConditionInput {
  category?: string | null;
  description: string;
  due_date?: string | null;
  monitoring_owner?: string | null;
  evidence_type?: string | null;
  /** true = must be met before a licence can be approved; false = ongoing. */
  pre_licensing_required?: boolean;
  /** Set when this condition adopts one proposed by a committee member. */
  proposal_id?: string | null;
}

export interface FpDeclinedProposal {
  proposal_id: string;
  reason: string;
}

export interface FpDeterminationInput {
  assessmentId: string;
  individualId: string;
  outcome: string;
  rationale: string;
  regulatorId?: string | null;
  effectiveFrom?: string | null;
  effectiveTo?: string | null;
  isCommitteeOverride?: boolean;
  overrideReason?: string | null;
  conditions?: FpDeterminationConditionInput[];
  declinedProposals?: FpDeclinedProposal[];
}

export const fpDeterminationRecord = (i: FpDeterminationInput) =>
  call<{ id: string; conditions_created: number }>('fp_determination_record', {
    _assessment_id: i.assessmentId,
    _individual_id: i.individualId,
    _outcome: i.outcome,
    _rationale: i.rationale,
    _regulator_id: i.regulatorId ?? null,
    _effective_from: i.effectiveFrom ?? null,
    _effective_to: i.effectiveTo ?? null,
    _is_committee_override: i.isCommitteeOverride ?? false,
    _override_reason: i.overrideReason ?? null,
    _conditions: i.conditions ?? [],
    _declined_proposals: i.declinedProposals ?? [],
  });

/* ------------------------------------------------------------------ committee */

export const fpCommitteeCreate = (i: {
  name: string;
  quorum: number;
  approvalThresholdPct: number;
  description?: string | null;
  regulatorId?: string | null;
}) =>
  call<{ id: string }>('fp_committee_create', {
    _name: i.name,
    _quorum: i.quorum,
    _approval_threshold_pct: i.approvalThresholdPct,
    _description: i.description ?? null,
    _regulator_id: i.regulatorId ?? null,
  });

export const fpCommitteeUpdate = (
  committeeId: string,
  patch: {
    name?: string | null;
    quorum?: number | null;
    approvalThresholdPct?: number | null;
    description?: string | null;
    isActive?: boolean | null;
    regulatorId?: string | null;
    clearRegulator?: boolean;
  },
) =>
  call('fp_committee_update', {
    _committee_id: committeeId,
    _name: patch.name ?? null,
    _quorum: patch.quorum ?? null,
    _approval_threshold_pct: patch.approvalThresholdPct ?? null,
    _description: patch.description ?? null,
    _is_active: patch.isActive ?? null,
    _regulator_id: patch.regulatorId ?? null,
    _clear_regulator: patch.clearRegulator ?? false,
  });

export const fpCommitteeMemberAdd = (i: {
  committeeId: string;
  userId: string;
  memberRole?: string | null;
  voteWeight?: number | null;
}) =>
  call<{ id: string }>('fp_committee_member_add', {
    _committee_id: i.committeeId,
    _user_id: i.userId,
    _member_role: i.memberRole ?? 'member',
    _vote_weight: i.voteWeight ?? 1,
  });

export const fpCommitteeMemberRemove = (memberId: string) =>
  call('fp_committee_member_remove', { _member_id: memberId });

export const fpCommitteeMemberSetActive = (memberId: string, isActive: boolean) =>
  call('fp_committee_member_set_active', { _member_id: memberId, _is_active: isActive });

export const fpCommitteeMemberSetWeight = (memberId: string, voteWeight: number) =>
  call('fp_committee_member_set_weight', { _member_id: memberId, _vote_weight: voteWeight });

export const fpCommitteeSetCastingVote = (committeeId: string, memberId: string | null) =>
  call('fp_committee_set_casting_vote', { _committee_id: committeeId, _member_id: memberId });

export const fpCommitteeCastVote = (
  assessmentId: string,
  vote: string,
  justification?: string | null,
  proposedConditions?: string[] | null,
) =>
  call('fp_committee_cast_vote', {
    _assessment_id: assessmentId,
    _vote: vote,
    _justification: justification ?? null,
    _proposed_conditions: proposedConditions && proposedConditions.length > 0 ? proposedConditions : null,
  });

/** Records a permanent recusal for one case. memberId is only for a committee manager acting for a member. */
export const fpCommitteeRecuse = (assessmentId: string, reason: string, memberId?: string | null) =>
  call('fp_committee_recuse', {
    _assessment_id: assessmentId,
    _reason: reason,
    _member_id: memberId ?? null,
  });

/** Open applications the caller may link a Fit & Proper case to (own regulators only). */
export const fpApplicationSearch = (q: string, limit = 10) =>
  call<{ id: string; application_number: string; license_type: string; status: string; applicant_name: string | null }[]>(
    'fp_application_search', { _q: q, _limit: limit });

/* ----------------------------------------------------------------- conditions */

export const fpConditionCreate = (i: {
  determinationId: string;
  individualId: string;
  category?: string | null;
  description: string;
  dueDate?: string | null;
  monitoringOwner?: string | null;
  evidenceType?: string | null;
  preLicensingRequired?: boolean;
}) =>
  call<{ id: string }>('fp_condition_create', {
    _determination_id: i.determinationId,
    _individual_id: i.individualId,
    _category: i.category ?? 'other',
    _description: i.description,
    _due_date: i.dueDate ?? null,
    _monitoring_owner: i.monitoringOwner ?? null,
    _evidence_type: i.evidenceType ?? null,
    _pre_licensing_required: i.preLicensingRequired ?? false,
  });

/** status: open | satisfied | waived | breached */
export const fpConditionSetStatus = (
  conditionId: string,
  status: string,
  note?: string | null,
) =>
  call('fp_condition_set_status', {
    _condition_id: conditionId,
    _status: status,
    _note: note ?? null,
  });

export const fpConditionRecordReminder = (conditionId: string) =>
  call('fp_condition_record_reminder', { _condition_id: conditionId });

export const fpConditionEvidenceSubmit = (i: {
  conditionId: string;
  filePath: string;
  fileName: string;
  fileSize?: number | null;
  description?: string | null;
}) =>
  call<{ id: string }>('fp_condition_evidence_submit', {
    _condition_id: i.conditionId,
    _file_path: i.filePath,
    _file_name: i.fileName,
    _file_size: i.fileSize ?? null,
    _description: i.description ?? null,
  });

/** reviewState: accepted | rejected */
export const fpConditionEvidenceReview = (
  evidenceId: string,
  reviewState: 'accepted' | 'rejected',
  reviewNote?: string | null,
) =>
  call('fp_condition_evidence_review', {
    _evidence_id: evidenceId,
    _review_state: reviewState,
    _review_note: reviewNote ?? null,
  });

/* ----------------------------------------------------------------- monitoring */

export const fpMonitoringEventRaise = (i: {
  individualId: string;
  eventType: string;
  summary: string;
  severity?: string | null;
  determinationId?: string | null;
  detail?: Record<string, unknown> | null;
}) =>
  call<{ id: string }>('fp_monitoring_event_raise', {
    _individual_id: i.individualId,
    _event_type: i.eventType,
    _summary: i.summary,
    _severity: i.severity ?? 'low',
    _determination_id: i.determinationId ?? null,
    _detail: i.detail ?? null,
  });

export const fpMonitoringEventAcknowledge = (eventId: string, note?: string | null) =>
  call('fp_monitoring_event_acknowledge', { _event_id: eventId, _note: note ?? null });

/* -------------------------------------------------------------------- appeals */

export const fpAppealFile = (i: {
  determinationId: string;
  individualId: string;
  grounds: string;
  licenseId?: string | null;
}) =>
  call<{ id: string }>('fp_appeal_file', {
    _individual_id: i.individualId,
    _determination_id: i.determinationId,
    _grounds: i.grounds,
    _license_id: i.licenseId ?? null,
  });

export const fpAppealAssignCommittee = (appealId: string, committeeId: string) =>
  call('fp_appeal_assign_committee', { _appeal_id: appealId, _committee_id: committeeId });

export const fpAppealStartReview = (appealId: string) =>
  call('fp_appeal_start_review', { _appeal_id: appealId });

export const fpAppealDecide = (appealId: string, decision: string, rationale: string) =>
  call('fp_appeal_decide', { _appeal_id: appealId, _decision: decision, _rationale: rationale });

export const fpAppealWithdraw = (appealId: string, reason: string) =>
  call('fp_appeal_withdraw', { _appeal_id: appealId, _reason: reason });

/* ---------------------------------------------------------------- declarations */

export const fpDeclarationInvitationCreate = (i: {
  assessmentId: string;
  individualId: string;
  tokenHash: string;
  verificationHash: string;
  channel: 'EMAIL' | 'SMS' | 'PORTAL';
  expiresAt: string;
  verificationHashAlt?: string | null;
  recipientEmail?: string | null;
  recipientPhone?: string | null;
  note?: string | null;
}) =>
  call<{ invitation_id: string }>('fp_declaration_invitation_create', {
    _assessment_id: i.assessmentId,
    _individual_id: i.individualId,
    _token_hash: i.tokenHash,
    _verification_hash: i.verificationHash,
    _channel: i.channel,
    _expires_at: i.expiresAt,
    _verification_hash_alt: i.verificationHashAlt ?? null,
    _recipient_email: i.recipientEmail ?? null,
    _recipient_phone: i.recipientPhone ?? null,
    _note: i.note ?? null,
  });

export const fpDeclarationInvitationResend = (i: {
  invitationId: string;
  tokenHash: string;
  expiresAt: string;
  recipientEmail?: string | null;
}) =>
  call<{ invitation_id: string }>('fp_declaration_invitation_resend', {
    _invitation_id: i.invitationId,
    _token_hash: i.tokenHash,
    _expires_at: i.expiresAt,
    _recipient_email: i.recipientEmail ?? null,
  });

/* -------------------------------------------- person master data & appointments */

/**
 * EPR-04 M2 — the subject register (`fp_individuals`) and the appointment
 * register (`fp_individual_roles`) are server-owned. Direct DML on both tables
 * is revoked from `authenticated`, so these are the only write paths.
 */

export interface FpIndividualMasterData {
  full_name?: string;
  national_id?: string | null;
  passport_number?: string | null;
  nationality?: string | null;
  date_of_birth?: string | null;
  email?: string | null;
  phone?: string | null;
  address?: string | null;
  notes?: string | null;
}

export const fpIndividualCreate = (payload: FpIndividualMasterData) =>
  call<{ id: string }>('fp_individual_create', { _payload: payload });

/** Master data only — register status is a separate governed operation. */
export const fpIndividualUpdate = (
  individualId: string,
  patch: FpIndividualMasterData,
  reason?: string | null,
) =>
  call('fp_individual_update', {
    _individual_id: individualId,
    _patch: patch,
    _reason: reason ?? null,
  });

/**
 * Register status only (`active` | `inactive`). Suspension and prohibition are
 * determination outcomes and are rejected by the server.
 */
export const fpIndividualSetDirectoryStatus = (
  individualId: string,
  status: 'active' | 'inactive',
  reason: string,
) =>
  call('fp_individual_set_directory_status', {
    _individual_id: individualId,
    _status: status,
    _reason: reason,
  });

export const fpRoleCreate = (i: {
  individualId: string;
  roleType: string;
  licenseeId?: string | null;
  isCurrent?: boolean;
  reassessmentCycleMonths?: number | null;
  effectiveFrom?: string | null;
  roleTitle?: string | null;
}) =>
  call<{ id: string }>('fp_role_create', {
    _individual_id: i.individualId,
    _role_type: i.roleType,
    _licensee_id: i.licenseeId ?? null,
    _is_current: i.isCurrent ?? true,
    _reassessment_cycle_months: i.reassessmentCycleMonths ?? null,
    _effective_from: i.effectiveFrom ?? null,
    _role_title: i.roleTitle ?? null,
  });

/** `next_reassessment_due` is computed by the server, never by the browser. */
export const fpRoleSetReassessmentCycle = (
  roleId: string,
  months: number | null,
  reason?: string | null,
) =>
  call('fp_role_set_reassessment_cycle', {
    _role_id: roleId,
    _months: months,
    _reason: reason ?? null,
  });

export const fpRoleEnd = (roleId: string, reason: string, effectiveTo?: string | null) =>
  call('fp_role_end', { _role_id: roleId, _reason: reason, _effective_to: effectiveTo ?? null });

/** People who may be added to a committee: active internal staff authorised for the
 *  committee's regulator and not already members. Same tests as fp_committee_member_add. */
export interface FpEligibleMember { id: string; full_name: string | null; email: string | null }
export const fpCommitteeEligibleMembers = async (committeeId: string): Promise<FpEligibleMember[]> =>
  (await call<FpEligibleMember[] | null>('fp_committee_eligible_members', { _committee_id: committeeId })) ?? [];
