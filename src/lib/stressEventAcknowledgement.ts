/**
 * Which acknowledgement state the Stress tab shows for an event.
 *
 * An event is acknowledged only when the server recorded a supervisor's
 * acknowledgement (`acknowledged_at`). The legacy `notified` flag was set
 * automatically by the previous system and never counts as a review.
 */
export const LEGACY_AUTO_MARKED_NOTE =
  'Marked automatically by the previous system; no supervisor review recorded.';

export type StressAcknowledgementState =
  | { kind: 'acknowledged'; at: string; by: string }
  | { kind: 'legacy_auto_marked' }
  | { kind: 'unacknowledged' };

export function stressAcknowledgementState(event: {
  acknowledged_at?: string | null;
  acknowledged_by_name?: string | null;
  notified?: boolean | null;
}): StressAcknowledgementState {
  if (event.acknowledged_at) {
    return { kind: 'acknowledged', at: event.acknowledged_at, by: event.acknowledged_by_name?.trim() || 'Supervisor' };
  }
  return event.notified ? { kind: 'legacy_auto_marked' } : { kind: 'unacknowledged' };
}
