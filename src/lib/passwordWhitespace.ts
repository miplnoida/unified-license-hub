export const WHITESPACE_PASSWORD_MESSAGE = 'Password cannot contain only spaces. Enter a password with non-space characters.';

/** Inspect only; never trim the password that will be submitted. */
export function passwordWhitespaceError(password: string): string | null {
  return password.length > 0 && password.trim().length === 0 ? WHITESPACE_PASSWORD_MESSAGE : null;
}