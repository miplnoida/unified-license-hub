/**
 * Spreadsheet programs run a cell that starts with =, +, - or @ (or a tab /
 * carriage return before one) as a formula. Text taken from records is written
 * with a leading apostrophe so it is always shown as text. Plain numbers
 * (including negative ones) are left as they are.
 */
const FORMULA_START = /^[=+\-@\t\r]/;
const PLAIN_NUMBER = /^[-+]?\d+(\.\d+)?$/;

export function csvSafeText(value: string): string {
  if (!value) return value;
  if (FORMULA_START.test(value) && !PLAIN_NUMBER.test(value)) return `'${value}`;
  return value;
}
