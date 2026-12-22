/**
 * Turns a refusal from the report-schedule routines into the sentence shown
 * to the user. The routines answer as `REPORT_SCHEDULE_<CODE>: <sentence>`;
 * anything else gets a plain fallback so no technical text reaches the screen.
 */
const CODED = /^REPORT_SCHEDULE_[A-Z_]+:\s*(.+)$/s;

export function scheduleErrorMessage(error: unknown): string {
  const raw = String((error as any)?.message ?? error ?? '').trim();
  const coded = CODED.exec(raw);
  if (coded) return coded[1].trim();
  if (/not authenticated/i.test(raw)) return 'Your session has ended. Please sign in again.';
  if (/not authorized|permission denied|row-level security/i.test(raw)) {
    return 'You do not have permission to manage report schedules.';
  }
  if (/not found or not owned/i.test(raw)) return 'That schedule no longer exists or belongs to someone else.';
  return 'The schedule could not be saved. Please try again.';
}

const EMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

/** Splits the typed recipient list and names the first entry that is not an email address. */
export function parseRecipients(text: string): { recipients: string[]; invalid: string | null } {
  const recipients = Array.from(new Set(text.split(/[,;\n]/).map((e) => e.trim().toLowerCase()).filter(Boolean)));
  const invalid = recipients.find((r) => !EMAIL.test(r)) ?? null;
  return { recipients, invalid };
}

export const SCHEDULE_STATUS_LABEL: Record<string, string> = {
  completed: 'Completed',
  failed: 'Failed',
  due: 'Due — generates when you open this page',
  skipped_owner_not_permitted: 'Paused — owner no longer permitted',
  generated_email_pending: 'Generated — email notice pending',
};
