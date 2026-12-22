/**
 * Wording shown when the server refuses to start a new licence application.
 * The server decides; this only turns its refusal into something the applicant can act on.
 */
export function applicationDraftCreateMessage(rawMessage: string | null | undefined, code?: string | null): string {
  const message = String(rawMessage || '').trim();
  if (/REGISTRATION_HANDOFF_REQUIRED/i.test(message)) {
    return 'You can start a licence application only after your registration has been approved. Please complete your registration, or wait for the decision on it, and then try again.';
  }
  if (/AUTH_REQUIRED/i.test(message)) {
    return 'Your session has ended. Please sign in again and then start the application.';
  }
  const cleaned = message.replace(/^[A-Z][A-Z0-9_]{3,}:\s*/, '');
  const isAccess = code === '42501' || /permission|forbidden|row-level security/i.test(message);
  if (isAccess) {
    return cleaned && !/row-level security|permission denied/i.test(cleaned)
      ? `This application could not be started: ${cleaned}`
      : 'Your account is not allowed to start this application. If you think this is a mistake, please contact the regulator.';
  }
  return 'Failed to create application: ' + (cleaned || 'Unable to create application draft.');
}
