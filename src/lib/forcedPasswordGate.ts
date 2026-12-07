// One decision for the whole signed-in area: while an account must change its
// password, the only page it may open is the password screen — whatever guard
// (or none) an individual page happens to use.
export const FORCED_PASSWORD_PATH = '/change-password';

export type ForcedPasswordGate = 'open' | 'password_screen_only' | 'redirect_to_password_screen';

export function forcedPasswordGate(
  user: { forcePasswordChange?: boolean } | null | undefined,
  pathname: string,
): ForcedPasswordGate {
  if (!user?.forcePasswordChange) return 'open';
  return pathname === FORCED_PASSWORD_PATH ? 'password_screen_only' : 'redirect_to_password_screen';
}
