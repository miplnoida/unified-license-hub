/**
 * Form versioning while a published version stays live.
 *
 * One form has at most one draft in progress. Saving edits to a published
 * form writes that draft and leaves the published version (and the form's
 * Published status) untouched; the draft carries the number it will receive
 * when published, so the admin sees "V2.0 · Published" next to "V3.0 · Draft".
 */
import { pickServedVersion, isVersionStarted, type VersionWindow } from '@/lib/formStartDate';

export type SchemaChange = 'major' | 'minor' | 'none';

export function parseVersionLabel(label: string | null | undefined): { maj: number; min: number } | null {
  const text = (label ?? '').toString().trim();
  if (!text) return null;
  const [a, b] = text.split('.').map((n) => Number(n));
  if (!Number.isFinite(a)) return null;
  return { maj: a, min: Number.isFinite(b) ? b : 0 };
}

/**
 * The number the next version gets, from the labels of the versions already
 * published: every edited version takes the next whole number (1.0, 2.0,
 * 3.0 …) — never a part number such as 1.1, whatever kind of change it is.
 * Used for the draft's label on save and for the final label on publish, so
 * the two can never disagree.
 */
export function nextVersionLabel(publishedLabels: Array<string | null | undefined>, change: SchemaChange): string {
  if (publishedLabels.length === 0) return '1.0';
  const parsed = publishedLabels
    .map(parseVersionLabel)
    .filter((p): p is { maj: number; min: number } => !!p)
    .sort((x, y) => (y.maj - x.maj) || (y.min - x.min));
  const base = parsed[0] ?? { maj: 1, min: 0 };
  if (change === 'none') return `${base.maj}.${base.min}`;
  return `${base.maj + 1}.0`;
}

/** "2.0" / "2.0.0" / integer fallback → "V2.0". */
export function displayVersion(label: string | null | undefined, intVersion?: number | null): string {
  const p = parseVersionLabel(label);
  if (p) return `V${p.maj}.${p.min}`;
  return `V${intVersion ?? 1}.0`;
}

/**
 * Saving in the builder never takes a published form away from applicants:
 * a form that is Published stays Published; anything else is saved as Draft.
 */
export function templateStatusAfterSave(currentStatus: string | null | undefined): 'published' | 'draft' {
  return currentStatus === 'published' ? 'published' : 'draft';
}

export interface VersionRowLike extends VersionWindow {
  id: string;
  version: number;
  status: string;
  semantic_version?: string | null;
}

export interface VersionSummary<T extends VersionRowLike> {
  /** Published version new applications receive right now. */
  live: T | null;
  /** Published version still waiting for its start date. */
  scheduled: T | null;
  /** The one draft in progress. */
  draft: T | null;
  /** Number the draft receives when published (null while nothing is published). */
  draftLabel: string | null;
}

export function summarizeVersions<T extends VersionRowLike>(rows: T[], atIso: string = new Date().toISOString()): VersionSummary<T> {
  const byVersionDesc = (a: T, b: T) => b.version - a.version;
  const published = rows.filter((r) => r.status === 'published');
  const live = pickServedVersion(published, atIso);
  const scheduled = published.filter((r) => !isVersionStarted(r, atIso)).sort(byVersionDesc)[0] ?? null;
  const draft = rows.filter((r) => r.status === 'draft').sort(byVersionDesc)[0] ?? null;
  const draftLabel = draft && published.length > 0
    ? nextVersionLabel(published.map((r) => r.semantic_version), 'major')
    : null;
  return { live, scheduled, draft, draftLabel };
}

/** The draft's number as shown: the next whole number after the published versions. */
export function draftDisplayVersion<T extends VersionRowLike>(summary: VersionSummary<T>): string {
  if (!summary.draft) return '';
  return displayVersion(summary.draftLabel ?? summary.draft.semantic_version, summary.draft.version);
}

/** "V2.0 · Published", "V3.0 · Draft", "V3.0 · Scheduled". */
export function versionChips<T extends VersionRowLike>(summary: VersionSummary<T>): Array<{ key: 'live' | 'scheduled' | 'draft'; text: string }> {
  const chips: Array<{ key: 'live' | 'scheduled' | 'draft'; text: string }> = [];
  if (summary.live) chips.push({ key: 'live', text: `${displayVersion(summary.live.semantic_version, summary.live.version)} · Published` });
  if (summary.scheduled) chips.push({ key: 'scheduled', text: `${displayVersion(summary.scheduled.semantic_version, summary.scheduled.version)} · Scheduled` });
  if (summary.draft) chips.push({ key: 'draft', text: `${draftDisplayVersion(summary)} · Draft` });
  return chips;
}
