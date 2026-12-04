/**
 * Licensing readiness as returned by the server (`application_licensing_readiness_view`
 * for staff, `application_requirements_status_view` for the applicant).
 * The browser never re-derives a gate, a diagnosis or a missing item; it only
 * labels what the server reported.
 */
export type RequirementDiagnosis =
  | 'CLEAR'
  | 'WAIVED'
  | 'NOT_STARTED'
  | 'DRAFT_INCOMPLETE'
  | 'DRAFT_NOT_SUBMITTED'
  | 'SUBMITTED_NOT_LINKED'
  | 'VERSION_MISMATCH'
  | 'CONFIGURATION_MISSING';

export interface RequirementMissingItem {
  section_id?: string | null;
  section_title?: string | null;
  field_id?: string | null;
  field_name?: string | null;
  label?: string | null;
  kind?: 'field' | 'document' | string;
}

export interface RequirementNotEvaluated {
  section_id?: string | null;
  section_title?: string | null;
  reason?: string | null;
}

export interface FormRequirementDetail {
  requirement_id: string;
  template_id: string;
  form_name: string;
  form_version_id?: string | null;
  form_version_label?: string | null;
  is_required: boolean;
  requirement_status?: string | null;
  outstanding: boolean;
  blocking: boolean;
  diagnosis: RequirementDiagnosis | string;
  reason?: string | null;
  auto_resolves?: boolean;
  response?: { id?: string | null; status?: string | null; submitted_at?: string | null; version_id?: string | null; source?: string | null } | null;
  field_evaluation?: 'EVALUATED' | 'PARTIAL' | 'NOT_EVALUATED' | 'NOT_APPLICABLE' | string;
  missing_items?: RequirementMissingItem[];
  not_evaluated?: RequirementNotEvaluated[];
}

export interface ReadinessGate {
  gate: string;
  state: string;
  reason?: string | null;
  detail?: { reason?: string | null } | null;
  required_count?: number;
  outstanding_count?: number;
  requirements?: FormRequirementDetail[];
  blockers?: unknown[];
}

export interface LicensingReadiness {
  state: string;
  can_decide?: boolean;
  gates?: ReadinessGate[];
}

/** What the applicant-safe server view returns: forms and documents only. */
export interface ApplicantRequirementsStatus {
  application_id: string;
  can_edit: boolean;
  state?: string | null;
  reason?: string | null;
  required_count?: number | null;
  outstanding_count?: number | null;
  requirements: FormRequirementDetail[];
}

const GATE_LABELS: Record<string, string> = {
  registration_handoff: 'Registration approval',
  workflow: 'Approval workflow',
  forms_documents: 'Forms and documents',
  fees: 'Fees',
  fit_and_proper: 'Fit and proper',
  conditions: 'Licence conditions',
  coordination: 'Coordination and decision gates',
};

const CLEAR_STATES = new Set(['PASS', 'NOT_APPLICABLE']);

export function readinessGateLabel(gate: string): string {
  return GATE_LABELS[gate] ?? gate.replace(/_/g, ' ');
}

export function isReadinessGateClear(gate: ReadinessGate): boolean {
  return CLEAR_STATES.has(String(gate?.state ?? ''));
}

/**
 * One-line reason for a prerequisite. Uses the server's sentence when there is
 * one; the counts are the server's own numbers and make no claim about why a
 * form is outstanding (that is the per-form diagnosis).
 */
export function readinessGateReason(gate: ReadinessGate): string {
  if (gate.reason) return gate.reason;
  if (gate.detail?.reason) return gate.detail.reason;
  if (gate.gate === 'forms_documents' && typeof gate.outstanding_count === 'number' && gate.outstanding_count > 0) {
    return `${gate.outstanding_count} of ${gate.required_count ?? gate.outstanding_count} required form(s) outstanding`;
  }
  if (gate.state === 'BUSINESS_CONFIGURATION_REQUIRED') return 'Regulator configuration is missing for this requirement';
  if (gate.state === 'REQUIRED_AND_INCOMPLETE') return 'Required and not yet complete';
  return String(gate.state ?? '');
}

/** Gates that stop final approval, in the order the server reported them. */
export function blockingReadinessGates(readiness: LicensingReadiness | null | undefined): ReadinessGate[] {
  const gates = Array.isArray(readiness?.gates) ? readiness!.gates! : [];
  return gates.filter((g) => !isReadinessGateClear(g));
}

export type RequirementTone = 'clear' | 'neutral' | 'incomplete' | 'attention';

const DIAGNOSIS_PRESENTATION: Record<string, { label: string; tone: RequirementTone }> = {
  CLEAR: { label: 'Submitted', tone: 'clear' },
  WAIVED: { label: 'Waived', tone: 'neutral' },
  NOT_STARTED: { label: 'Not started', tone: 'incomplete' },
  DRAFT_INCOMPLETE: { label: 'Incomplete', tone: 'incomplete' },
  DRAFT_NOT_SUBMITTED: { label: 'Not submitted', tone: 'incomplete' },
  SUBMITTED_NOT_LINKED: { label: 'Submitted, link not recorded', tone: 'attention' },
  VERSION_MISMATCH: { label: 'Form version mismatch', tone: 'attention' },
  CONFIGURATION_MISSING: { label: 'Configuration missing', tone: 'attention' },
};

export function requirementPresentation(req: Pick<FormRequirementDetail, 'diagnosis'>): { label: string; tone: RequirementTone } {
  return DIAGNOSIS_PRESENTATION[String(req?.diagnosis ?? '')] ?? { label: String(req?.diagnosis ?? 'Unknown'), tone: 'attention' };
}

/** Server-reported missing items, grouped by the section they sit in. */
export function groupMissingItemsBySection(
  items: RequirementMissingItem[] | null | undefined,
): Array<{ sectionId: string | null; sectionTitle: string; items: RequirementMissingItem[] }> {
  const groups: Array<{ sectionId: string | null; sectionTitle: string; items: RequirementMissingItem[] }> = [];
  for (const item of Array.isArray(items) ? items : []) {
    const sectionId = item.section_id ?? null;
    const sectionTitle = item.section_title || 'Untitled section';
    let group = groups.find((g) => g.sectionId === sectionId && g.sectionTitle === sectionTitle);
    if (!group) {
      group = { sectionId, sectionTitle, items: [] };
      groups.push(group);
    }
    group.items.push(item);
  }
  return groups;
}

/** Opens the application's forms view on one form and, when known, one section. */
export function requirementFormLink(applicationId: string, templateId: string, sectionId?: string | null): string {
  const params = new URLSearchParams({ tab: 'form', form: templateId });
  if (sectionId) params.set('section', sectionId);
  return `/applications/${applicationId}?${params.toString()}`;
}

const NOT_EVALUATED_REASONS: Record<string, string> = {
  REPEATABLE_SECTION: 'repeating entries are not checked item by item',
  HIDDEN_SECTION: 'section is hidden from the applicant',
};

export function notEvaluatedReasonLabel(reason: string | null | undefined): string {
  return NOT_EVALUATED_REASONS[String(reason ?? '')] ?? 'not checked item by item';
}
