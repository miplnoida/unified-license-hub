/** External channels never inherit internal notes, even from trusted workers. */
const INTERNAL_FIELDS = [
  'comments', 'comment', 'action_comments', 'remarks', 'remark', 'note', 'notes',
  'reason', 'edit_reason', 'message', 'description', 'body', 'content', 'summary',
  'justification', 'rationale', 'reply', 'excerpt', 'internal_comments',
  'internal_notes', 'confidential_remarks', 'subject_override', 'body_override',
] as const;

export function externalNotificationVars(
  vars: Record<string, unknown>,
  canEnterExternalComment: boolean,
): Record<string, unknown> {
  const out = { ...vars };
  for (const key of INTERNAL_FIELDS) delete out[key];
  delete out.external_comment;
  if (canEnterExternalComment && typeof vars.external_comment === 'string') {
    // The approved template uses this explicit token; no implicit alias to internal remarks.
    const comment = vars.external_comment.trim();
    if (comment.length > 0 && comment.length <= 2000 && !/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f]/.test(comment)) {
      out.external_comment = comment.replace(/<[^>]*>/g, ' ')
        .replace(/\b(?:[a-z][a-z0-9+.-]*:\/\/|www\.)\S+/gi, '[link removed]')
        .replace(/[^\S\n]+/g, ' ').trim();
    }
  }
  return out;
}