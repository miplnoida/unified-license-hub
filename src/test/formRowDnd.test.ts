import { describe, expect, it } from 'vitest';
import { moveFieldInSection, moveRowInSection } from '@/lib/formRowDnd';
import type { FormField, FormSection } from '@/types/formBuilder';

const f = (id: string): FormField => ({
  id, type: 'text', label: id, fieldName: id, required: id === 'a',
  conditionalLogic: { any: id },
} as unknown as FormField);

const section = (): FormSection => ({
  id: 's1', title: 'Section 1', sortOrder: 0, isRepeatable: false,
  rows: [
    { id: 'r1', columns: 1, fields: [f('a')] },
    { id: 'r2', columns: 3, fields: [f('b'), null, f('c')] },
    { id: 'r3', columns: 2, fields: [f('d'), f('e')] },
  ],
  fields: [],
} as FormSection);

const layout = (s: FormSection) => (s.rows || []).map((r) => r.fields.map((x) => x?.id ?? null));
const ids = (s: FormSection) => s.fields.map((x) => x.id).sort();

describe('form builder drag and drop moves', () => {
  it('moves a field into an empty slot and leaves its old slot empty', () => {
    const before = section();
    const after = moveFieldInSection(before, { rowId: 'r1', slot: 0 }, { rowId: 'r2', slot: 1 });
    expect(layout(after)).toEqual([[null], ['b', 'a', 'c'], ['d', 'e']]);
    expect(after.rows!.map((r) => r.columns)).toEqual([1, 3, 2]);
    expect(after.rows![1].fields[1]).toBe(before.rows![0].fields[0]);
  });

  it('swaps two fields when the destination is occupied, across rows and within a row', () => {
    const across = moveFieldInSection(section(), { rowId: 'r2', slot: 2 }, { rowId: 'r3', slot: 0 });
    expect(layout(across)).toEqual([['a'], ['b', null, 'd'], ['c', 'e']]);
    const within = moveFieldInSection(section(), { rowId: 'r3', slot: 0 }, { rowId: 'r3', slot: 1 });
    expect(layout(within)).toEqual([['a'], ['b', null, 'c'], ['e', 'd']]);
  });

  it('keeps every field exactly once and the flat field list in layout order', () => {
    const after = moveFieldInSection(section(), { rowId: 'r3', slot: 1 }, { rowId: 'r1', slot: 0 });
    expect(ids(after)).toEqual(['a', 'b', 'c', 'd', 'e']);
    expect(after.fields.map((x) => x.id)).toEqual(['e', 'b', 'c', 'd', 'a']);
  });

  it('ignores a drop on the same slot, an empty source or an unknown slot', () => {
    const s = section();
    expect(moveFieldInSection(s, { rowId: 'r1', slot: 0 }, { rowId: 'r1', slot: 0 })).toBe(s);
    expect(moveFieldInSection(s, { rowId: 'r2', slot: 1 }, { rowId: 'r1', slot: 0 })).toBe(s);
    expect(moveFieldInSection(s, { rowId: 'r1', slot: 0 }, { rowId: 'r2', slot: 3 })).toBe(s);
    expect(moveFieldInSection(s, { rowId: 'r1', slot: 0 }, { rowId: 'nope', slot: 0 })).toBe(s);
  });

  it('moves a row with its fields in the same columns', () => {
    const down = moveRowInSection(section(), 'r1', 3);
    expect(layout(down)).toEqual([['b', null, 'c'], ['d', 'e'], ['a']]);
    const up = moveRowInSection(section(), 'r3', 0);
    expect(layout(up)).toEqual([['d', 'e'], ['a'], ['b', null, 'c']]);
    expect(up.rows!.map((r) => r.columns)).toEqual([2, 1, 3]);
    expect(ids(up)).toEqual(['a', 'b', 'c', 'd', 'e']);
  });

  it('treats a drop beside the row itself as no move', () => {
    const s = section();
    expect(moveRowInSection(s, 'r2', 1)).toBe(s);
    expect(moveRowInSection(s, 'r2', 2)).toBe(s);
  });
});
