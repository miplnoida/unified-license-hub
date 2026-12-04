/**
 * Licensing readiness as returned by the server (`application_licensing_readiness`).
 * The browser never re-derives a gate; it only labels what the server reported.
 */
export interface ReadinessGate {
  gate: string;
  state: string;
  reason?: string | null;
  detail?: { reason?: string | null } | null;
  required_count?: number;
  outstanding_count?: number;
}

export interface LicensingReadiness {
  state: string;
  can_decide?: boolean;
  gates?: ReadinessGate[];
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

export function readinessGateReason(gate: ReadinessGate): string {
  if (gate.reason) return gate.reason;
  if (gate.detail?.reason) return gate.detail.reason;
  if (gate.gate === 'forms_documents' && typeof gate.outstanding_count === 'number' && gate.outstanding_count > 0) {
    return `${gate.outstanding_count} of ${gate.required_count ?? gate.outstanding_count} required form(s) not yet submitted`;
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
