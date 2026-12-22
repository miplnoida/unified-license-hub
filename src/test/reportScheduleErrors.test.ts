import { describe, expect, it } from 'vitest';
import { parseRecipients, scheduleErrorMessage } from '@/pages/reports/lib/scheduleErrors';

describe('report schedule refusals', () => {
  it('shows the sentence the routine gave, without its code', () => {
    expect(scheduleErrorMessage({ message: 'REPORT_SCHEDULE_RECIPIENT_NOT_STAFF: a@b.com is not an active staff account with report access' }))
      .toBe('a@b.com is not an active staff account with report access');
  });
  it('never shows technical text for an uncoded failure', () => {
    expect(scheduleErrorMessage({ message: 'new row violates row-level security policy for table "report_schedules"' }))
      .toBe('You do not have permission to manage report schedules.');
    expect(scheduleErrorMessage({ message: 'syntax error at or near "x"' }))
      .toBe('The schedule could not be saved. Please try again.');
  });
});

describe('schedule recipients', () => {
  it('trims, lower-cases and removes repeats', () => {
    expect(parseRecipients(' A@Org.com, a@org.com ;b@org.com ')).toEqual({ recipients: ['a@org.com', 'b@org.com'], invalid: null });
  });
  it('names the entry that is not an email address', () => {
    expect(parseRecipients('a@org.com, not-an-email').invalid).toBe('not-an-email');
  });
});
