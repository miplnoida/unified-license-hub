// ─── Drag-and-drop layout moves for the Form Builder ───
// Pure helpers: they only re-arrange existing row/field objects, so field IDs,
// properties, validation, conditional logic and answer mappings are untouched.

import type { FormField, FormRow, FormSection } from '@/types/formBuilder';
import { syncSectionFields } from '@/lib/formRows';

export interface FieldSlotRef {
  rowId: string;
  slot: number;
}

/**
 * Move a whole row to the insertion position `insertIndex` (0…rows.length,
 * counted before the row is lifted). Fields keep their column positions.
 */
export function moveRowInSection(section: FormSection, rowId: string, insertIndex: number): FormSection {
  const rows = (section.rows || []).slice();
  const from = rows.findIndex((r) => r.id === rowId);
  if (from < 0) return section;
  const clamped = Math.max(0, Math.min(rows.length, insertIndex));
  const to = clamped > from ? clamped - 1 : clamped;
  if (to === from) return section;
  const [moved] = rows.splice(from, 1);
  rows.splice(to, 0, moved);
  return syncSectionFields({ ...section, rows });
}

/**
 * Move a field to another slot of the same section. An empty destination
 * receives the field; an occupied one swaps with it. Column counts never change.
 */
export function moveFieldInSection(section: FormSection, from: FieldSlotRef, to: FieldSlotRef): FormSection {
  if (from.rowId === to.rowId && from.slot === to.slot) return section;
  const rows = section.rows || [];
  const fromRow = rows.find((r) => r.id === from.rowId);
  const toRow = rows.find((r) => r.id === to.rowId);
  if (!fromRow || !toRow) return section;
  if (from.slot < 0 || from.slot >= fromRow.columns || to.slot < 0 || to.slot >= toRow.columns) return section;
  const moving: FormField | null = fromRow.fields[from.slot] || null;
  if (!moving) return section;
  const displaced: FormField | null = toRow.fields[to.slot] || null;

  const padded = (r: FormRow) => {
    const f = r.fields.slice(0, r.columns);
    while (f.length < r.columns) f.push(null);
    return f;
  };
  const next = rows.map((r) => {
    if (r.id !== from.rowId && r.id !== to.rowId) return r;
    const fields = padded(r);
    if (r.id === from.rowId) fields[from.slot] = displaced;
    if (r.id === to.rowId) fields[to.slot] = moving;
    return { ...r, fields };
  });
  return syncSectionFields({ ...section, rows: next });
}
