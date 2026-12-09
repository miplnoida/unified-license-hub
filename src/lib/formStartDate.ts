/**
 * Form version start dates.
 *
 * A start date is a calendar date in the business timezone
 * (Settings → General → Timezone, stored as `utc-5`, `utc+0` …). It is saved
 * as the instant of midnight on that date in the business timezone, so every
 * customer sees the form become available at the same moment. The server
 * enforces the same rule (`form_version_start_date_guard`).
 */

export const START_DATE_PAST_MESSAGE = 'Start date must be today or later.';

const DEFAULT_OFFSET_MINUTES = -5 * 60;
const ISO_DATE = /^\d{4}-\d{2}-\d{2}$/;

/** `utc-5` → -300, `utc+5:30` → 330. Unknown values use the app default. */
export function businessOffsetMinutes(setting?: string | null): number {
  const m = /^utc([+-])(\d{1,2})(?::?(\d{2}))?$/.exec((setting || '').trim().toLowerCase());
  if (!m) return DEFAULT_OFFSET_MINUTES;
  const sign = m[1] === '-' ? -1 : 1;
  return sign * (Number(m[2]) * 60 + Number(m[3] || 0));
}

/** Today's calendar date (`YYYY-MM-DD`) in the business timezone. */
export function businessToday(setting?: string | null, now: Date = new Date()): string {
  return new Date(now.getTime() + businessOffsetMinutes(setting) * 60_000).toISOString().slice(0, 10);
}

/** The instant of midnight at the start of `date` in the business timezone. */
export function businessDateStartIso(date: string, setting?: string | null): string {
  const utcMidnight = Date.parse(`${date}T00:00:00Z`);
  return new Date(utcMidnight - businessOffsetMinutes(setting) * 60_000).toISOString();
}

/** The calendar date a stored start instant stands for (date-input value). */
export function startDateInputValue(iso?: string | null, setting?: string | null): string {
  if (!iso) return '';
  const t = Date.parse(iso);
  if (Number.isNaN(t)) return '';
  // Dates saved before the business-timezone rule were written at 00:00 UTC.
  if (t % 86_400_000 === 0) return new Date(t).toISOString().slice(0, 10);
  return new Date(t + businessOffsetMinutes(setting) * 60_000).toISOString().slice(0, 10);
}

/** Inline error for a typed or picked start date; empty means "start today". */
export function startDateError(date: string, setting?: string | null, now: Date = new Date()): string | null {
  if (!date) return null;
  if (!ISO_DATE.test(date) || Number.isNaN(Date.parse(`${date}T00:00:00Z`))) return START_DATE_PAST_MESSAGE;
  return date < businessToday(setting, now) ? START_DATE_PAST_MESSAGE : null;
}

/** True when a save was refused by the server's start-date rule. */
export function isStartDateRefusal(err: unknown): boolean {
  const message = (err as any)?.message;
  return typeof message === 'string' && message.includes(START_DATE_PAST_MESSAGE);
}

export interface VersionWindow {
  version?: number | null;
  effective_from?: string | null;
  effective_until?: string | null;
}

/** A version whose start date has arrived (or that has none). */
export function isVersionStarted(v: VersionWindow, atIso: string = new Date().toISOString()): boolean {
  return !v.effective_from || Date.parse(v.effective_from) <= Date.parse(atIso);
}

/** Started and not past its inclusive end day. */
export function isVersionEffective(v: VersionWindow, atIso?: string): boolean {
  const nowIso = atIso || new Date().toISOString();
  if (!isVersionStarted(v, nowIso)) return false;
  if (!v.effective_until) return true;
  const until = new Date(v.effective_until);
  until.setUTCHours(23, 59, 59, 999);
  return until.toISOString() >= nowIso;
}

/**
 * The published version served to customers: the highest version inside its
 * window, else (older forms without a current window) the highest started
 * one. A version still waiting for its start date is never served.
 */
export function pickServedVersion<T extends VersionWindow>(published: T[], atIso?: string): T | null {
  const nowIso = atIso || new Date().toISOString();
  const byVersionDesc = (a: T, b: T) => (b.version || 0) - (a.version || 0);
  const started = published.filter((v) => isVersionStarted(v, nowIso)).sort(byVersionDesc);
  return started.find((v) => isVersionEffective(v, nowIso)) ?? started[0] ?? null;
}

/**
 * When a replacement is published, earlier versions stay open until the end
 * of the month — or until the replacement's start date when that is later, so
 * new applications are never left without a version.
 */
export function previousVersionRetireIso(monthEndIso: string, replacementStartIso: string): string {
  return Date.parse(replacementStartIso) > Date.parse(monthEndIso) ? replacementStartIso : monthEndIso;
}
