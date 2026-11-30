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
  const list = [...ids].slice(0, 50);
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
  const { data: apps } = await admin.from("applications").select("applicant_id, regulator_id").in("id", list);
  for (const a of apps || []) {
    if (a.regulator_id && QA_REGULATOR_IDS.has(String(a.regulator_id))) return true;
    if (a.applicant_id) {
      const { data: p } = await admin.from("profiles").select("email").eq("id", a.applicant_id).maybeSingle();
      if (isQaEmail(p?.email)) return true;
    }
  }
  return false;
}
