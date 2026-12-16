/**
 * How a stored form answer is worded on every read-only screen (Preview, Review & Submit,
 * Submitted Forms, staff review). Display only: stored answers are never changed here.
 *
 *  - An unanswered question reads "Not provided"; an empty table cell reads "—".
 *  - 0, No and false are answers and are shown as entered.
 *  - Dates stay yyyy-mm-dd; a tick box reads Yes / No.
 *  - Table rows that are blank across every configured column are not rows, and only the
 *    question's configured columns are read, in their configured order.
 */
import { formatDateOnly, formatDateTime } from '@/lib/datetime';
import { tableRowIsBlank } from '@/lib/tableAnswers';

export const ANSWER_DASH = '—';
export const ANSWER_NOT_PROVIDED = 'Not provided';
export const ANSWER_LOADING = 'Loading…';
export const ANSWER_UNAVAILABLE = 'Unable to load this answer. Refresh the page to try again.';

export interface AnswerColumn { id: string; label: string; type?: string; options?: string[] }

const PLAIN_DATE = /^\d{4}-\d{2}-\d{2}$/;
const ISO_INSTANT = /^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}/;
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Nothing was entered. 0 and false are answers, never blanks. */
export function isBlankAnswer(value: unknown): boolean {
  if (value === undefined || value === null) return true;
  if (typeof value === 'string') return value.trim() === '';
  if (Array.isArray(value)) return value.every(isBlankAnswer);
  if (typeof value === 'object') return Object.keys(value as object).length === 0;
  return false;
}

export interface AnswerTextOptions {
  type?: string;
  /** Stored value → wording, for answers saved as a record id. */
  labels?: Record<string, string>;
}

/** The answer as text, or null when nothing was entered. */
export function answerText(value: unknown, options: AnswerTextOptions = {}): string | null {
  if (isBlankAnswer(value)) return null;
  if (typeof value === 'boolean') return value ? 'Yes' : 'No';
  if (options.type === 'checkbox' && (value === 'true' || value === 'false')) return value === 'true' ? 'Yes' : 'No';
  if (Array.isArray(value)) {
    const parts = value.map((item) => answerText(item, options)).filter((part): part is string => part !== null);
    return parts.length > 0 ? parts.join(', ') : null;
  }
  if (typeof value === 'object') {
    const record = value as Record<string, unknown>;
    const named = record.label ?? record.name ?? record.fileName ?? record.value;
    return named !== undefined && named !== null && typeof named !== 'object' ? String(named) : JSON.stringify(value);
  }
  const text = String(value);
  if (options.labels && Object.prototype.hasOwnProperty.call(options.labels, text)) return options.labels[text];
  if (options.type === 'date' || options.type === 'datetime') {
    if (PLAIN_DATE.test(text)) return formatDateOnly(text, text);
    if (ISO_INSTANT.test(text)) return options.type === 'datetime' ? formatDateTime(text, text) : formatDateOnly(text, text);
  }
  return text;
}

/** A tick box is always an answer: ticked is Yes, anything else is No. */
export function checkboxAnswer(value: unknown): 'Yes' | 'No' {
  return value === true || value === 'true' ? 'Yes' : 'No';
}

/** Rows the applicant actually entered, read only through the configured columns. */
export function tableAnswerRows(value: unknown, columns: AnswerColumn[]): Array<Record<string, unknown>> {
  if (!Array.isArray(value)) return [];
  const ids = columns.map((column) => column.id);
  return value.filter(
    (row): row is Record<string, unknown> => !!row && typeof row === 'object' && !Array.isArray(row) && !tableRowIsBlank(row, ids),
  );
}

/** Long answers and paragraphs take the full width instead of half a row. */
export function isWideAnswer(value: unknown): boolean {
  return typeof value === 'string' && (value.length > 60 || value.includes('\n'));
}

export interface MasterAnswerField {
  type?: string;
  fieldName: string;
  optionSource?: string;
  masterDataTypeCode?: string;
}

export function isMasterDataAnswerField(field: MasterAnswerField | null | undefined): boolean {
  return !!field && field.optionSource === 'master_data' && !!field.masterDataTypeCode
    && ['select', 'multi_select', 'radio'].includes(String(field.type));
}

/** Record ids stored as answers to list-backed questions, so their names can be looked up. */
export function collectMasterItemIds(fields: MasterAnswerField[], answerSets: Array<Record<string, unknown> | null | undefined>): string[] {
  const ids = new Set<string>();
  for (const field of fields) {
    if (!isMasterDataAnswerField(field)) continue;
    for (const answers of answerSets) {
      const raw = answers?.[field.fieldName];
      for (const item of Array.isArray(raw) ? raw : [raw]) {
        if (typeof item === 'string' && UUID_RE.test(item)) ids.add(item);
      }
    }
  }
  return Array.from(ids).sort();
}

export interface MasterNameState { names: Record<string, string>; loading: boolean; failed: boolean }

/**
 * Wording for an answer stored as a record id. A name still loading, or one that could not be
 * read, says so; it is never shown as an empty answer or as the raw id.
 */
export function masterAnswerText(value: unknown, state: MasterNameState): string | null {
  if (isBlankAnswer(value)) return null;
  const items = (Array.isArray(value) ? value : [value]).filter((item) => !isBlankAnswer(item)).map(String);
  if (items.some((item) => UUID_RE.test(item) && state.names[item] === undefined)) {
    if (state.loading) return ANSWER_LOADING;
    return ANSWER_UNAVAILABLE;
  }
  return items.map((item) => state.names[item] ?? item).join(', ');
}
