// A deactivated account may not keep working in a session it opened before it
// was deactivated. New sign-ins are already refused by the sign-in block; this
// decides when an already-open session must be ended on the screen.
export const DEACTIVATED_NOTICE =
  'This account has been deactivated. Please contact your administrator.';

export function isDeactivatedAccount(
  user: { status?: string | null } | null | undefined,
): boolean {
  return (user?.status ?? '').trim().toLowerCase() === 'inactive';
}
