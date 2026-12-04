export const PENDING_DESTINATIONS_KEY = ['integration-pending-destinations'] as const;

/** Host of an https address, lower-cased; null when the address is not a plain https address. */
export function destinationHost(raw: string | null | undefined): string | null {
  const m = /^https:\/\/([^/:?#\s]+)/i.exec((raw ?? '').trim());
  return m ? m[1].toLowerCase() : null;
}

/** True when saving this address would be held for a second person's approval instead of applied. */
export function addressNeedsApproval(next: string | null | undefined, approvedHost: string | null | undefined): boolean {
  const value = (next ?? '').trim();
  if (!value) return false;
  return destinationHost(value) !== (approvedHost ?? null);
}

const DECISION_MESSAGES: Record<string, string> = {
  destination_approval_needs_second_person: 'The person who proposed this address cannot approve it. Another Super Administrator must approve.',
  destination_approval_super_admin_only: 'Only a Super Administrator can approve a new address.',
  no_pending_destination: 'There is no address change waiting for approval on this connection.',
  destination_not_allowed: 'This address is not allowed. Use a plain https address.',
  permission_denied: 'You are not allowed to decide this address change.',
};

export function destinationDecisionMessage(error: unknown): string {
  const text = error instanceof Error ? error.message : String((error as { message?: string })?.message ?? error ?? '');
  for (const [code, message] of Object.entries(DECISION_MESSAGES)) {
    if (text.includes(code)) return message;
  }
  return text || 'The decision could not be saved.';
}
