/**
 * Completeness of a table answer when the applicant presses Next.
 * This is a screen check only; the server's mandatory-item list
 * (`form_missing_required_items`) still treats any added row as an answer.
 */
import { personNameError } from './personName';

function cellIsBlank(v: unknown): boolean {
  if (v === undefined || v === null) return true;
  if (typeof v === 'string') return v.trim() === '';
  if (Array.isArray(v)) return v.length === 0;
  return false;
}

export function tableRowIsBlank(row: unknown, columnIds: string[]): boolean {
  if (!row || typeof row !== 'object') return true;
  const r = row as Record<string, unknown>;
  const keys = columnIds.length > 0 ? columnIds : Object.keys(r);
  return keys.every((k) => cellIsBlank(r[k]));
}

/** Error text for a mandatory table whose rows are blank, or null. */
export function requiredTableError(label: string, value: unknown, columnIds: string[]): string | null {
  if (!Array.isArray(value) || value.length === 0) return `${label} is required — fill in at least one row`;
  const blank = value.map((row, i) => (tableRowIsBlank(row, columnIds) ? i + 1 : 0)).filter(Boolean);
  if (blank.length === 0) return null;
  if (blank.length === value.length) return `${label} is required — fill in at least one row`;
  return `${label}: complete or remove any blank rows`;
}

/**
 * Period-series tables: a table whose choice column lists a numbered series
 * (Year 1, Year 2, Year 3 …) asks for one complete row per period.
 */
export interface SeriesTableColumn { id: string; label: string; type: string; options?: string[] }

const SERIES_OPTION = /^(year|yr|quarter|month|period)\s*\d+$/i;

export function seriesColumn(columns: SeriesTableColumn[]): SeriesTableColumn | null {
  return columns.find((c) => c.type === 'select' && (c.options?.length ?? 0) >= 2
    && c.options!.every((o) => SERIES_OPTION.test(String(o).trim()))) ?? null;
}

/** One starter row per period, so the applicant sees every row that is expected. */
export function seriesStarterRows(columns: SeriesTableColumn[]): Array<Record<string, unknown>> | null {
  const col = seriesColumn(columns);
  return col ? col.options!.map((o) => ({ [col.id]: o })) : null;
}

function listOf(items: string[]): string {
  return items.length <= 1 ? items.join('') : `${items.slice(0, -1).join(', ')} and ${items[items.length - 1]}`;
}

/** Error text when a period-series table does not hold one complete row per period, or null. */
export function seriesTableError(label: string, value: unknown, columns: SeriesTableColumn[]): string | null {
  const col = seriesColumn(columns);
  if (!col) return null;
  const ids = columns.map((c) => c.id);
  const rows = (Array.isArray(value) ? value : []).filter((r) => !tableRowIsBlank(r, ids)) as Array<Record<string, unknown>>;
  const options = col.options!;
  const others = columns.filter((c) => c.id !== col.id);
  const untouched = rows.every((r) => tableRowIsBlank(r, others.map((c) => c.id)));
  if (untouched) return `${label} is required — complete ${listOf(options)}`;
  const unnamed = rows.findIndex((r) => cellIsBlank(r[col.id]));
  if (unnamed >= 0) return `${label}: choose the ${col.label} for each row that has values`;
  const seen = rows.map((r) => String(r[col.id]));
  const repeated = options.filter((o) => seen.filter((s) => s === o).length > 1);
  if (repeated.length) return `${label}: ${listOf(repeated)} is entered more than once — keep one row for each ${col.label.toLowerCase()}`;
  const missing = options.filter((o) => !seen.includes(o));
  if (missing.length) return `${label}: ${listOf(missing)} ${missing.length > 1 ? 'are' : 'is'} missing — all of ${listOf(options)} must be completed`;
  for (const o of options) {
    const row = rows.find((r) => String(r[col.id]) === o)!;
    const gaps = others.filter((c) => cellIsBlank(row[c.id])).map((c) => c.label);
    if (gaps.length) return `${label}: enter ${listOf(gaps)} for ${o}`;
  }
  return null;
}

/** The check Next applies to a table answer: period-series rule first, then the blank-row rule. */
export function tableAnswerError(label: string, value: unknown, columns: SeriesTableColumn[], required: boolean): string | null {
  if (seriesColumn(columns)) {
    const ids = columns.map((c) => c.id);
    const started = Array.isArray(value) && value.some((r) => !tableRowIsBlank(r, ids.filter((id) => id !== seriesColumn(columns)!.id)));
    return required || started ? seriesTableError(label, value, columns) : null;
  }
  return required ? requiredTableError(label, value, columns.map((c) => c.id)) : null;
}

export const TABLE_DATE_FORMAT = 'yyyy-mm-dd';

/**
 * Columns that must be filled in every started row. In a period-series table that
 * is every value column; in any other mandatory table it is the date columns.
 */
export function requiredTableColumnIds(columns: SeriesTableColumn[], required: boolean): string[] {
  const period = seriesColumn(columns);
  if (period) return columns.filter(c => c.id !== period.id).map(c => c.id);
  return required ? columns.filter(c => c.type === 'date').map(c => c.id) : [];
}

/** Keep structural table errors, but identify every missing period-series cell separately. */
function tableCompletenessIssues(label: string, value: unknown, columns: SeriesTableColumn[], required: boolean): Array<{ row: number | null; columnId: string | null; label: string; message: string }> {
  const error = tableAnswerError(label, value, columns, required);
  if (!error) {
    // A mandatory table's date cells: a row the applicant has started needs its date.
    const dateIds = requiredTableColumnIds(columns, required);
    if (dateIds.length === 0 || !Array.isArray(value)) return [];
    const ids = columns.map(c => c.id);
    return value.flatMap((row, index) => tableRowIsBlank(row, ids) ? [] : columns
      .filter(c => dateIds.includes(c.id) && cellIsBlank(row?.[c.id]))
      .map(c => ({ row: index, columnId: c.id, label: `${label} → ${c.label}`, message: `${c.label} is required. Enter a date as ${TABLE_DATE_FORMAT}.` })));
  }
  const period = seriesColumn(columns);
  const rows = Array.isArray(value) ? value : [];
  // Missing/duplicate periods and untouched tables retain their existing guidance.
  if (period && period.options!.every(o => rows.filter(r => r?.[period.id] === o).length === 1)
    && rows.every(r => !cellIsBlank(r?.[period.id]))
    && rows.some(r => columns.some(c => c.id !== period.id && !cellIsBlank(r?.[c.id])))) {
    const issues = rows.flatMap((row, index) => columns
      .filter(c => c.id !== period.id && cellIsBlank(row?.[c.id]))
      .map(c => ({ row: index, columnId: c.id, label: `${label} → ${c.label} (${row[period.id]})`, message: `${c.label} is required for ${row[period.id]}` })));
    if (issues.length) return issues;
  }
  return [{ row: null, columnId: null, label, message: error }];
}

/** Completeness and person-name checks share cell keys for submit and correction. */
export function tableAnswerIssues(label: string, value: unknown, columns: SeriesTableColumn[], required: boolean): Array<{ row: number | null; columnId: string | null; label: string; message: string }> {
  const issues = tableCompletenessIssues(label, value, columns, required);
  if (!Array.isArray(value)) return issues;
  for (const [index, row] of value.entries()) {
    for (const column of columns) {
      const message = personNameError(column, row?.[column.id]);
      if (message) issues.push({ row: index, columnId: column.id, label: `${label} → ${column.label}`, message });
    }
  }
  return issues;
}
