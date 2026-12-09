import { describe, it, expect } from 'vitest';
import {
  nextVersionLabel, displayVersion, templateStatusAfterSave, summarizeVersions, versionChips,
} from '@/lib/formVersionDraft';
import { classifySchemaChange } from '@/hooks/useFormTemplates';

const NOW = '2026-12-09T12:00:00.000Z';
const field = (name: string, extra: Record<string, unknown> = {}) => ({ id: name, type: 'text', fieldName: name, label: name, ...extra });
const section = (fields: any[]) => [{ id: 's1', title: 'Details', fields, rows: [] }] as any;

describe('preparing the next version while the published one stays live', () => {
  it('adding fields to V2.0 makes the draft V3.0', () => {
    const v2 = section([field('a')]);
    const draft = section([field('a'), field('b'), field('c')]);
    expect(nextVersionLabel(['1.0', '2.0'], classifySchemaChange(v2, draft))).toBe('3.0');
  });

  it('adding another field to the same draft keeps it V3.0', () => {
    const v2 = section([field('a')]);
    const draft = section([field('a'), field('b'), field('c'), field('d')]);
    expect(nextVersionLabel(['1.0', '2.0'], classifySchemaChange(v2, draft))).toBe('3.0');
  });

  it('after V3.0 is published the next revision is V4.0', () => {
    const v3 = section([field('a'), field('b')]);
    const draft = section([field('a'), field('b'), field('e')]);
    expect(nextVersionLabel(['1.0', '2.0', '3.0'], classifySchemaChange(v3, draft))).toBe('4.0');
  });

  it('numbers the first version 1.0 and reads three-part labels', () => {
    expect(nextVersionLabel([], 'major')).toBe('1.0');
    expect(nextVersionLabel(['1.0.0'], 'major')).toBe('2.0');
    expect(nextVersionLabel(['2.0'], 'minor')).toBe('3.0');
    expect(nextVersionLabel(['1.0'], 'minor')).toBe('2.0');
    expect(displayVersion('1.0.0')).toBe('V1.0');
    expect(displayVersion(null, 3)).toBe('V3.0');
  });

  it('saving never unpublishes a live form', () => {
    expect(templateStatusAfterSave('published')).toBe('published');
    expect(templateStatusAfterSave('draft')).toBe('draft');
    expect(templateStatusAfterSave('archived')).toBe('draft');
    expect(templateStatusAfterSave(null)).toBe('draft');
  });

  it('shows V2.0 · Published beside V3.0 · Draft', () => {
    const rows = [
      { id: 'v1', version: 1, status: 'published', semantic_version: '1.0', effective_from: '2026-01-01T00:00:00Z', effective_until: '2026-06-30T00:00:00Z' },
      { id: 'v2', version: 2, status: 'published', semantic_version: '2.0', effective_from: '2026-06-01T00:00:00Z', effective_until: null },
      { id: 'v3', version: 3, status: 'draft', semantic_version: '3.0', effective_from: null, effective_until: null },
    ];
    const summary = summarizeVersions(rows, NOW);
    expect(summary.live?.id).toBe('v2');
    expect(versionChips(summary).map((c) => c.text)).toEqual(['V2.0 · Published', 'V3.0 · Draft']);
  });

  it('shows an older draft saved as 1.1 as the next whole number', () => {
    const rows = [
      { id: 'v1', version: 2, status: 'published', semantic_version: '1.0', effective_from: '2026-12-10T05:00:00Z', effective_until: null },
      { id: 'd', version: 3, status: 'draft', semantic_version: '1.1', effective_from: null, effective_until: null },
    ];
    expect(versionChips(summarizeVersions(rows, NOW)).map((c) => c.text)).toEqual(['V1.0 · Scheduled', 'V2.0 · Draft']);
  });

  it('keeps V2.0 live while a published V3.0 waits for its start date', () => {
    const rows = [
      { id: 'v2', version: 2, status: 'published', semantic_version: '2.0', effective_from: '2026-06-01T00:00:00Z', effective_until: '2026-12-31T23:59:59Z' },
      { id: 'v3', version: 4, status: 'published', semantic_version: '3.0', effective_from: '2026-12-20T05:00:00Z', effective_until: null },
    ];
    const summary = summarizeVersions(rows, NOW);
    expect(summary.live?.id).toBe('v2');
    expect(versionChips(summary).map((c) => c.text)).toEqual(['V2.0 · Published', 'V3.0 · Scheduled']);
    expect(summarizeVersions(rows, '2026-12-20T05:00:01.000Z').live?.id).toBe('v3');
  });
});
