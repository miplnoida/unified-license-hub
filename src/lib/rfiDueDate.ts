import { currentDateInputValue } from './declarationDate';

export const RFI_DUE_DATE_PAST_MESSAGE = 'Overall due date cannot be in the past. Select today or a future date.';
export const RFI_ITEM_DUE_DATE_AFTER_OVERALL_MESSAGE = 'Item due date cannot be later than the overall due date.';

/** Optional dates stay optional. Compare calendar dates, not time-of-day. */
export function rfiDueDateError(value: string, now: Date = new Date()): string | null {
  return value && value < currentDateInputValue(now) ? RFI_DUE_DATE_PAST_MESSAGE : null;
}

/** An item may be due on the overall deadline, but never after it. */
export function rfiItemDueDateError(itemDueDate: string, overallDueDate: string): string | null {
  return itemDueDate && overallDueDate && itemDueDate > overallDueDate
    ? RFI_ITEM_DUE_DATE_AFTER_OVERALL_MESSAGE
    : null;
}
