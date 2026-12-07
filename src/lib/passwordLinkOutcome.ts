// Decides what the "set a new password from a one-time link" screen does with the
// server's answer. The direct password route changes the password WITHOUT clearing
// the "must change password" requirement, so it is used only when the server says
// the account has no staff/institution profile (applicants) — never after an outage.
export type PasswordLinkResult = {
  ok?: boolean;
  code?: string;
  error_code?: string;
  message?: string;
  password_changed?: boolean;
} | null;

export type PasswordLinkNext =
  | { kind: 'done' }
  | { kind: 'direct_route' }
  | { kind: 'stop'; message: string };

export function nextStepForPasswordLink(result: PasswordLinkResult): PasswordLinkNext {
  if (result?.password_changed === true) return { kind: 'done' };
  if (result?.code === 'profile_not_found') return { kind: 'direct_route' };
  if (result?.error_code === 'same_password') {
    return { kind: 'stop', message: 'This is already your current password. Please choose a different one.' };
  }
  if (result?.code === 'password_rejected' && result.message) return { kind: 'stop', message: result.message };
  return {
    kind: 'stop',
    message: 'The password could not be changed right now. Nothing was changed — please try again.',
  };
}
