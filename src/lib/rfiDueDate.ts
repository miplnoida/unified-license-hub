import { currentDateInputValue } from './declarationDate';

export const RFI_DUE_DATE_PAST_MESSAGE = 'Overall due date cannot be in the past. Select today or a future date.';

/** Optional dates stay optional. Compare calendar dates, not time-of-day. */
export function rfiDueDateError(value: string, now: Date = new Date()): string | null {
  return value && value < currentDateInputValue(now) ? RFI_DUE_DATE_PAST_MESSAGE : null;
}