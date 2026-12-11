/**
 * Wording for the result of "Re-derive obligations" (returns_derive_entity_obligations).
 * The server returns exact counts and, when nothing changed, the reason.
 */
export interface ObligationsDerivedResult {
  created?: number | null;
  closed?: number | null;
  reason?: string | null;
}

export function obligationsDerivedMessage(res: ObligationsDerivedResult | null | undefined): string {
  const created = Number(res?.created ?? 0) || 0;
  const closed = Number(res?.closed ?? 0) || 0;
  if (created === 0 && closed === 0) {
    const reason = (res?.reason ?? '').trim() || 'nothing needed to change';
    return `No obligations changed: ${reason}`;
  }
  return `Obligations updated: ${created} created, ${closed} closed`;
}
