/**
 * A saved draft belongs to the person who wrote it. Another party's unsent
 * draft (for example a regulator officer's draft reply on a thread the
 * institution can read) must never be listed, edited or discarded by anyone else.
 */
export function ownDrafts<T extends { is_draft: boolean; author_id: string | null }>(
  messages: T[],
  currentUserId: string | null | undefined,
): T[] {
  if (!currentUserId) return [];
  return messages.filter((m) => m.is_draft && m.author_id === currentUserId);
}

/** Messages a thread reader may be shown: everything sent, plus only their own drafts. */
export function readableMessages<T extends { is_draft: boolean; author_id: string | null }>(
  messages: T[],
  currentUserId: string | null | undefined,
): T[] {
  return messages.filter((m) => !m.is_draft || (!!currentUserId && m.author_id === currentUserId));
}
