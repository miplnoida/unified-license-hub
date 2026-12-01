// QA notification safety (approved N1a, E2). Temporary for the certification window.
// External email is withheld when an event originates from QA activity: it
// references a QA identity or the QA regulator, even if the recipient is real.
// In-app notices still flow. Real business events are never affected.
// Rollback: remove the import/calls in dispatch-notification-event and send-notification.

export const QA_REGULATOR_IDS = new Set(["7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece"]);
const QA_EMAIL_PATTERNS = [/^qa-e\d+[-a-z0-9]*@/i, /^agent-test\+[a-z0-9]+@example\.com$/i, /@qa\.olras\.invalid$/i];

export function isQaEmail(email: unknown): boolean {
  return typeof email === "string" && QA_EMAIL_PATTERNS.some((r) => r.test(email.trim()));
}

const UUID = /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/gi;

function collectIds(v: unknown, out: Set<string>, depth = 0) {
  if (depth > 4 || v == null) return;
  if (typeof v === "string") { for (const m of v.match(UUID) || []) out.add(m.toLowerCase()); return; }
  if (Array.isArray(v)) { v.forEach((x) => collectIds(x, out, depth + 1)); return; }
  if (typeof v === "object") Object.values(v as Record<string, unknown>).forEach((x) => collectIds(x, out, depth + 1));
}

/** True when the event references a QA user, the QA regulator, or a record owned by either. */
export async function isQaOriginated(admin: any, entityType: string | null | undefined, entityId: string | null | undefined, payload: unknown): Promise<boolean> {
  // E3-N2: durable marker stamped server-side on the queue row at creation.
  // Read from the database (never trusted from the payload) so a deleted profile cannot hide QA origin.
  const queueId = (payload as any)?._queue_id;
  if (typeof queueId === "string") {
    const { data: q } = await admin.from("notification_event_queue").select("qa_origin").eq("id", queueId).maybeSingle();
    if (q?.qa_origin === true) return true;
  }
  // Events about a QA registrant carry its @qa address but no profile id yet
  // (e.g. registration.new_submission), so a QA address in the payload also
  // withholds external email. Suppression only ever withholds; it never sends.
  const p = (payload || {}) as Record<string, unknown>;
  if ([p.email, p.applicant_email, p.recipient_email, p.user_email].some(isQaEmail)) return true;
  const ids = new Set<string>();
  collectIds(entityId, ids); collectIds(payload, ids);
  if (!ids.size) return false;
  // E3-N6: derived alerts (e.g. system_health.dispatch_failure_repeated) name only
  // the failed notice; follow it back to the record the notice was about.
  const { data: logs } = await admin.from("notification_dispatch_log").select("entity_id, payload").in("id", [...ids].slice(0, 50));
  for (const l of logs || []) {
    const lp = (l.payload || {}) as Record<string, unknown>;
    if ([lp.email, lp.applicant_email, lp.recipient_email, lp.user_email].some(isQaEmail)) return true;
    collectIds(l.entity_id, ids); collectIds(l.payload, ids);
  }
  const list = [...ids].slice(0, 80);
  if (list.some((id) => QA_REGULATOR_IDS.has(id))) return true;
  const { data: reg } = await admin.from("qa_identity_registry").select("user_id").in("user_id", list).limit(1);
  if ((reg || []).length) return true;
  const { data: profs } = await admin.from("profiles").select("email").in("id", list);
  if ((profs || []).some((p: any) => isQaEmail(p.email))) return true;
  const { data: pre } = await admin.from("pre_license_users").select("email").in("id", list);
  if ((pre || []).some((u: any) => isQaEmail(u.email))) return true;
  // E3-N3b: registration workflow events carry only the registration id.
  const { data: regs } = await admin.from("registrations").select("email").in("id", list);
  if ((regs || []).some((r: any) => isQaEmail(r.email))) return true;
  // E3-N5: payment events name only the payment; resolve its application.
  const { data: pays } = await admin.from("payments").select("application_id").in("id", list);
  for (const py of pays || []) if (py.application_id) list.push(String(py.application_id));
  // E3-N7: derived records (workflow tasks, licences, receipts, assessments…) name
  // only themselves; follow them to the application / licence / workflow they belong to.
  const HOPS: Array<[string, string[]]> = [
    ["approval_workflow_versions", ["workflow_id"]],
    ["workflow_instances", ["entity_id", "workflow_id"]],
    ["approval_actions", ["application_id", "entity_id"]],
    ["fee_assessments", ["application_id", "license_id"]],
    ["payment_receipts", ["application_id"]],
    ["license_renewals", ["license_id"]],
    ["compliance_returns", ["license_id"]],
    ["licensees", ["license_id", "applicant_id"]],
    ["licenses", ["application_id"]],
  ];
  for (const [table, cols] of HOPS) {
    const { data: rows } = await admin.from(table).select(cols.join(", ")).in("id", list.slice(0, 80));
    for (const r of rows || []) for (const c of cols) if (r[c] && !list.includes(String(r[c]))) list.push(String(r[c]));
  }
  // Configuration and case records owned by the QA regulator.
  const REGULATOR_OWNED = ["approval_workflows", "licenses", "complaints", "examinations", "return_filings", "license_appeals", "form_templates", "fee_configurations", "services"];
  for (const table of REGULATOR_OWNED) {
    const { data: rows } = await admin.from(table).select("regulator_id").in("id", list.slice(0, 80));
    if ((rows || []).some((r: any) => r.regulator_id && QA_REGULATOR_IDS.has(String(r.regulator_id)))) return true;
  }
  // Re-check people reached through the hops (e.g. licensee → applicant).
  const { data: pre2 } = await admin.from("pre_license_users").select("email").in("id", list.slice(0, 80));
  if ((pre2 || []).some((u: any) => isQaEmail(u.email))) return true;
  const { data: apps } = await admin.from("applications").select("applicant_id, regulator_id").in("id", list.slice(0, 80));
  for (const a of apps || []) {
    if (a.regulator_id && QA_REGULATOR_IDS.has(String(a.regulator_id))) return true;
    if (a.applicant_id) {
      const { data: p } = await admin.from("profiles").select("email").eq("id", a.applicant_id).maybeSingle();
      if (isQaEmail(p?.email)) return true;
    }
  }
  return false;
}

/**
 * Same decision as isQaOriginated, but a lookup error is thrown instead of being
 * read as "not QA". Used where an uncertain origin must be reported separately
 * (system-health monitor) rather than silently treated as genuine.
 */
export async function isQaOriginatedStrict(admin: any, entityType: string | null | undefined, entityId: string | null | undefined, payload: unknown): Promise<boolean> {
  const strict = {
    from: (table: string) => wrapStrict(admin.from(table)),
  };
  return await isQaOriginated(strict, entityType, entityId, payload);
}

function wrapStrict(builder: any): any {
  return new Proxy(builder, {
    get(target, prop) {
      if (prop === "then") {
        return (resolve: any, reject: any) =>
          target.then((res: any) => (res?.error ? reject(new Error(String(res.error.message || res.error))) : resolve(res)), reject);
      }
      const v = target[prop];
      if (typeof v !== "function") return v;
      return (...args: any[]) => {
        const next = v.apply(target, args);
        return next && typeof next.then === "function" ? wrapStrict(next) : next;
      };
    },
  });
}

/**
 * E3-N7: order of the gates applied to one notice row before delivery.
 * QA origin wins over template validation for external email only; every other
 * case keeps the previous behaviour (template failure, else proceed).
 */
export function emailGateDecision(channel: string, qaOrigin: boolean, missingTokens: string[]): "qa_suppressed" | "template_failure" | "proceed" {
  if (channel === "email" && qaOrigin) return "qa_suppressed";
  if (missingTokens.length > 0) return "template_failure";
  return "proceed";
}

/** E3-N7: retries (manual or automatic) never send external email for a QA-originated stored row. Lookup errors withhold. */
export async function retryMustBeWithheld(admin: any, row: { channel?: string | null; entity_type?: string | null; entity_id?: string | null; payload?: unknown; recipient_email?: string | null }): Promise<boolean> {
  if (row.channel !== "email") return false;
  if (isQaEmail(row.recipient_email)) return true;
  return await isQaOriginatedStrict(admin, row.entity_type, row.entity_id, row.payload).catch(() => true);
}
