export type SetupEmailOutcome = { status: 'accepted' | 'not_sent' | 'not_requested'; code?: string };

/** Provider acceptance is not proof of inbox delivery; failure never undoes account creation. */
export async function requestSetupEmail(
  requested: boolean,
  send: () => PromiseLike<{ data: { success?: boolean; skipped?: string } | null; error: unknown }>,
): Promise<SetupEmailOutcome> {
  if (!requested) return { status: 'not_requested' };
  try {
    const result = await send();
    if (result.error) return { status: 'not_sent', code: 'SEND_FAILED' };
    if (result.data?.success === true) return { status: 'accepted' };
    return { status: 'not_sent', code: result.data?.skipped ? 'EMAIL_WITHHELD' : 'SEND_FAILED' };
  } catch {
    return { status: 'not_sent', code: 'SEND_FAILED' };
  }
}