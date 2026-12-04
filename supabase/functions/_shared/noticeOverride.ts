// Wording edited by the acting officer in the notice preview. The officer may reword a notice
// that is configured for the step and action they are performing; who receives it and which
// template it belongs to always come from the stored workflow configuration, never the request.

const MAX_OVERRIDES = 25;
const MAX_SUBJECT = 300;
const MAX_BODY = 20_000;
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export interface NoticeOverride { subject?: string; body?: string }

/** Removes anything that could run or load content in the recipient's mail client. */
export function plainNoticeText(value: unknown, max: number, singleLine: boolean): string | undefined {
  if (typeof value !== "string") return undefined;
  let text = value
    .replace(/<\s*(script|style|iframe|object|embed|form|svg|math|link|meta|base)\b[\s\S]*?(<\s*\/\s*\1\s*>|$)/gi, "")
    .replace(/<[^>]*>/g, "");
  // Drop control characters (tab, line feed and carriage return are kept).
  text = Array.from(text).filter((ch) => {
    const c = ch.charCodeAt(0);
    return !(c < 32 && c !== 9 && c !== 10 && c !== 13) && c !== 127;
  }).join("");
  if (singleLine) text = text.replace(/[\r\n]+/g, " ");
  text = text.trim().slice(0, max);
  return text.length > 0 ? text : undefined;
}

/**
 * Accepts only well-formed entries: a binding id plus plain-text subject and body. Entries for
 * bindings that are not configured on the step being acted on are ignored by the caller, which
 * looks overrides up only by the ids of the rows it loaded for that step and action.
 */
export function noticeOverrideMap(raw: unknown): Map<string, NoticeOverride> {
  const map = new Map<string, NoticeOverride>();
  if (!Array.isArray(raw)) return map;
  for (const entry of raw.slice(0, MAX_OVERRIDES)) {
    if (!entry || typeof entry !== "object") continue;
    const { binding_id, subject, body } = entry as Record<string, unknown>;
    if (typeof binding_id !== "string" || !UUID.test(binding_id)) continue;
    const clean: NoticeOverride = {
      subject: plainNoticeText(subject, MAX_SUBJECT, true),
      body: plainNoticeText(body, MAX_BODY, false),
    };
    if (clean.subject || clean.body) map.set(binding_id, clean);
  }
  return map;
}
