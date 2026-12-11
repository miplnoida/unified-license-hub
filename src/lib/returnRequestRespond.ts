/**
 * Which return-filing requests an institution may answer. Mirrors the server
 * command `returns_respond_to_request`: only OPEN requests of kind RFI or
 * CORRECTION; amendment and extension requests have their own decisions.
 */
export const RESPONDABLE_REQUEST_KINDS = ['RFI', 'CORRECTION'] as const;

export function isRespondableRequest(request: { request_kind: string; status: string }): boolean {
  return request.status === 'OPEN'
    && (RESPONDABLE_REQUEST_KINDS as readonly string[]).includes(request.request_kind);
}

/** A server count that could not be read is shown as unavailable, never as zero. */
export function countOrUnavailable(value: unknown): number | null {
  return typeof value === 'number' && Number.isFinite(value) ? value : null;
}
