// Decides what the "set a new password from a one-time link" screen does with the
// server's answer. The browser never sends a password to the sign-in service itself:
// the server route handles staff, institution and applicant accounts and protects the
// password before it is stored, so any other answer stops with nothing changed.
export type PasswordLinkResult = {
  ok?: boolean;
  code?: string;
  error_code?: string;
  message?: string;
  password_changed?: boolean;
} | null;

export type PasswordLinkNext =
  | { kind: 'done' }
  | { kind: 'stop'; message: string };

export function nextStepForPasswordLink(result: PasswordLinkResult): PasswordLinkNext {
  if (result?.password_changed === true) return { kind: 'done' };
  if (result?.error_code === 'same_password') {
    return { kind: 'stop', message: 'This is already your current password. Please choose a different one.' };
  }
  if (result?.code === 'password_rejected' && result.message) return { kind: 'stop', message: result.message };
  if (result?.code?.startsWith('current_password_') && result.message) return { kind: 'stop', message: result.message };
  return {
    kind: 'stop',
    message: 'The password could not be changed right now. Nothing was changed — please try again.',
  };
}
