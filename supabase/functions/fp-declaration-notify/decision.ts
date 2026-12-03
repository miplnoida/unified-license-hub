// Pure decisions for sending a Fit & Proper declaration invitation email (DS-1).
// The browser supplies only the one-time link token it generated and the kind of
// notice; the recipient, wording and authority are all resolved on the server
// from the stored invitation.

export type NoticeKind = "invite" | "reminder";

export interface StoredInvitation {
  id: string;
  token_hash: string | null;
  status: string | null;
  expires_at: string | null;
  submitted_at: string | null;
  sent_at: string | null;
  recipient_email: string | null;
}

export type SendDecision =
  | { ok: true; recipient: string }
  | { ok: false; status: number; code: string };

const EMAIL_RE = /^[^\s@<>"',;]+@[^\s@<>"',;]+\.[^\s@<>"',;]+$/;
const TOKEN_RE = /^[A-Za-z0-9-]{32,128}$/;

export function isRawToken(value: unknown): value is string {
  return typeof value === "string" && TOKEN_RE.test(value);
}

/**
 * Decide whether the stored invitation may be emailed now.
 * - the caller must be able to read the invitation under the database rules;
 * - the invitation must be open (not submitted, expired or superseded);
 * - it must not have been emailed already (duplicate guard);
 * - the recipient is the address stored with the invitation, else the
 *   individual's address on file. Nothing from the request is used.
 */
export function invitationSendDecision(input: {
  invitation: StoredInvitation | null;
  callerCanRead: boolean;
  individualEmail: string | null | undefined;
  now: Date;
}): SendDecision {
  const inv = input.invitation;
  if (!inv || !input.callerCanRead) return { ok: false, status: 403, code: "invitation_not_authorised" };
  if (inv.submitted_at) return { ok: false, status: 409, code: "declaration_already_submitted" };
  if (!["PENDING", "SENT"].includes(String(inv.status ?? "").toUpperCase())) {
    return { ok: false, status: 409, code: "invitation_not_open" };
  }
  if (!inv.expires_at || new Date(inv.expires_at).getTime() <= input.now.getTime()) {
    return { ok: false, status: 409, code: "invitation_expired" };
  }
  if (inv.sent_at) return { ok: false, status: 409, code: "already_sent" };
  const recipient = (inv.recipient_email || input.individualEmail || "").trim();
  if (!EMAIL_RE.test(recipient)) return { ok: false, status: 422, code: "no_recipient_on_file" };
  return { ok: true, recipient };
}

/** Base address for the declaration link: configured address first, else an allow-listed page origin. */
export function portalBase(configured: string | null | undefined, origin: string | null, originAllowed: boolean): string | null {
  const pick = (configured || "").trim() || (origin && originAllowed ? origin : "");
  if (!/^https?:\/\/[^\s/]+$/i.test(pick.replace(/\/+$/, ""))) return null;
  return pick.replace(/\/+$/, "");
}

export function escapeHtml(value: string): string {
  return value.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]!));
}

export function buildDeclarationEmail(input: {
  kind: NoticeKind;
  individualName: string | null | undefined;
  entityName: string | null | undefined;
  link: string;
}): { subject: string; text: string; html: string } {
  const name = (input.individualName || "").trim() || "Applicant";
  const entity = (input.entityName || "").trim();
  const reminder = input.kind === "reminder";
  const subject = reminder
    ? "Reminder: Fit & Proper Declaration — Action Required"
    : "Fit & Proper Declaration — Action Required";
  const lead = reminder
    ? "This is a reminder that your Fit & Proper Personal Questionnaire Declaration"
    : "You have been invited to complete a Fit & Proper Personal Questionnaire Declaration";
  const tail = reminder ? " is still outstanding." : ".";
  const entityLine = entity ? ` in connection with your role at ${entity}` : "";
  const text = [
    `Dear ${name},`,
    "",
    `${lead}${entityLine}${tail}`,
    "",
    "Please use the link below to access the secure declaration form:",
    input.link,
    "",
    "When prompted, verify your identity using your date of birth and the last 4 digits of your national ID or passport number.",
    "",
    "This link expires in 7 days. If you did not expect this request, please disregard this message.",
    "",
    "Regards,",
    "The Compliance Team",
  ].join("\n");
  const link = escapeHtml(input.link);
  const entityHtml = entity ? ` in connection with your role at <strong>${escapeHtml(entity)}</strong>` : "";
  const html = `<div style="font-family:sans-serif;max-width:600px;margin:0 auto;padding:24px;color:#1a1a1a">
<h2 style="margin-top:0;color:#111827">${reminder ? "Reminder: Fit &amp; Proper Declaration" : "Fit &amp; Proper Declaration — Action Required"}</h2>
<p>Dear <strong>${escapeHtml(name)}</strong>,</p>
<p>${reminder ? "This is a reminder that your" : "You have been invited to complete a"} <strong>Fit &amp; Proper Personal Questionnaire Declaration</strong>${entityHtml}${tail}</p>
<p>Click the button below to access the secure declaration form:</p>
<p style="text-align:center;margin:32px 0"><a href="${link}" style="background:#2563eb;color:#fff;padding:12px 28px;border-radius:6px;text-decoration:none;font-weight:600;display:inline-block">Complete Declaration Form</a></p>
<p style="font-size:13px;color:#6b7280">Or copy this link into your browser:<br><span style="word-break:break-all;color:#2563eb">${link}</span></p>
<p>When prompted, you will need your <strong>date of birth</strong> and the <strong>last 4 digits of your national ID or passport number</strong> to verify your identity.</p>
<p style="color:#dc2626;font-size:13px">This link expires in 7 days.</p>
<hr style="border:none;border-top:1px solid #e5e7eb;margin:24px 0">
<p style="font-size:12px;color:#9ca3af">This is an automated message from the Regulatory Compliance Portal. Do not reply to this email.</p>
</div>`;
  return { subject, text, html };
}
