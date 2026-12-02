/**
 * Plain-language reason for a refused or failed portal-user creation
 * (create-web-user). A refused request reaches the browser as a generic
 * "non-2xx status code" error whose real reason sits in the response body.
 */
const GENERIC = 'The portal user could not be created. Please try again.';
const NOT_PERMITTED = 'You do not have permission to create portal users for this institution.';

function isTechnical(message: string): boolean {
  return /non-2xx|edge function|failed to (send|fetch)|status code/i.test(message);
}

export async function describeCreateWebUserFailure(data: unknown, error: unknown): Promise<string> {
  const fromData = (data as { error?: unknown } | null)?.error;
  if (typeof fromData === 'string' && fromData.trim()) return fromData;

  const context = (error as { context?: { status?: number; clone?: () => { json: () => Promise<unknown> } } } | null)?.context;
  const status = context?.status;
  let bodyMessage = '';
  try {
    const body = (await context?.clone?.().json()) as { error?: unknown; message?: unknown } | undefined;
    const candidate = body?.error ?? body?.message;
    if (typeof candidate === 'string') bodyMessage = candidate.trim();
  } catch {
    // Body was not JSON; fall back to the status.
  }

  if (status === 401) return 'Your session has ended. Please sign in again.';
  if (status === 403) {
    return bodyMessage && !/^(forbidden|unauthorized)$/i.test(bodyMessage) && !isTechnical(bodyMessage)
      ? bodyMessage
      : NOT_PERMITTED;
  }
  if (bodyMessage && !isTechnical(bodyMessage)) return bodyMessage;

  const message = (error as { message?: unknown } | null)?.message;
  if (typeof message === 'string' && message.trim() && !isTechnical(message)) return message;
  return GENERIC;
}
