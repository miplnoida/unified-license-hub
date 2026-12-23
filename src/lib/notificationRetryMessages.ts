/** Plain wording for a refused or failed notification resend; never shows a technical code. */
export function retryRefusalMessage(code?: string | null): string {
  switch (code) {
    case 'qa_suppressed':
      return 'This is a test-account notice and is held; it was not resent.';
    case 'forbidden':
      return 'Only an administrator can resend notifications.';
    case 'log entry not found':
      return 'This delivery record no longer exists.';
    case 'no_email_on_retry':
      return 'This notice has no email address on record, so it cannot be resent.';
    case 'unsupported channel':
      return 'Notices on this channel cannot be resent.';
    case 'in_app_failed':
      return 'The in-app notice could not be created. Please try again.';
    default:
      return 'The notice was not resent. Please try again, or contact an administrator if it keeps happening.';
  }
}
