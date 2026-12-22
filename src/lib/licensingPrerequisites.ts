/**
 * Licence prerequisites: whether a fee, Fit & Proper check, forms, licence conditions or an
 * inspection must be in place before a licence decision. The server applies the most specific
 * active setting (service, then category, sub-sector, sector, then regulator-wide); this module
 * only labels the settings and checks a new one before it is sent. Saving, permission and the
 * change history stay with the governed configuration commands.
 */
export const PREREQUISITE_KEYS = ['fees', 'fit_and_proper', 'forms_documents', 'conditions', 'inspection'] as const;
export type PrerequisiteKey = (typeof PREREQUISITE_KEYS)[number];

export const PREREQUISITE_LABELS: Record<PrerequisiteKey, string> = {
  fees: 'Fees',
  fit_and_proper: 'Fit & Proper',
  forms_documents: 'Forms and documents',
  conditions: 'Licence conditions',
  inspection: 'Inspection',
};

export type PrerequisiteApplicability = 'REQUIRED' | 'NOT_APPLICABLE';

export const APPLICABILITY_LABELS: Record<PrerequisiteApplicability, string> = {
  REQUIRED: 'Required before approval',
  NOT_APPLICABLE: 'Not applicable',
};

export interface PrerequisiteRow {
  id: string;
  gate_key: string;
  applicability: string;
  regulator_id: string | null;
  sector_id: string | null;
  sub_sector_id: string | null;
  category_id: string | null;
  service_id: string | null;
  license_type: string | null;
  notes: string | null;
  is_active: boolean;
  retired_at: string | null;
  updated_at?: string | null;
}

export interface PrerequisiteDraft {
  gateKey: PrerequisiteKey | '';
  applicability: PrerequisiteApplicability | '';
  sectorId: string | null;
  subSectorId: string | null;
  categoryId: string | null;
  serviceId: string | null;
  notes: string;
  reason: string;
}

export const EMPTY_PREREQUISITE_DRAFT: PrerequisiteDraft = {
  gateKey: '', applicability: '', sectorId: null, subSectorId: null, categoryId: null, serviceId: null, notes: '', reason: '',
};

const same = (a: string | null | undefined, b: string | null | undefined) => (a || '') === (b || '');

/** The first problem that stops a setting from being saved, or null when it may be sent. */
export function prerequisiteDraftProblem(
  draft: PrerequisiteDraft,
  existing: PrerequisiteRow[],
  regulatorId: string | null,
  editingId?: string | null,
): string | null {
  if (!regulatorId) return 'Choose the working regulator first.';
  if (!draft.gateKey) return 'Select the prerequisite.';
  if (!draft.applicability) return 'Select whether the prerequisite applies.';
  if (draft.subSectorId && !draft.sectorId) return 'Select the sector of this sub-sector.';
  if (draft.categoryId && !draft.subSectorId) return 'Select the sub-sector of this category.';
  if (draft.reason.trim().length < 5) return 'Give a short reason for this change (at least 5 characters).';
  const clash = existing.some((row) =>
    row.id !== editingId
    && !row.retired_at
    && row.gate_key === draft.gateKey
    && same(row.regulator_id, regulatorId)
    && same(row.sector_id, draft.sectorId)
    && same(row.sub_sector_id, draft.subSectorId)
    && same(row.category_id, draft.categoryId)
    && same(row.service_id, draft.serviceId)
    && !row.license_type);
  if (clash) return 'A setting for this prerequisite and scope already exists. Edit that one instead.';
  return null;
}

/** Columns sent to the governed save command. */
export function prerequisitePayload(draft: PrerequisiteDraft, regulatorId: string) {
  return {
    gate_key: draft.gateKey,
    applicability: draft.applicability,
    regulator_id: regulatorId,
    sector_id: draft.sectorId,
    sub_sector_id: draft.subSectorId,
    category_id: draft.categoryId,
    service_id: draft.serviceId,
    notes: draft.notes.trim() || null,
    is_active: true,
  };
}

export interface PrerequisiteNames {
  sectors: Record<string, string>;
  subSectors: Record<string, string>;
  categories: Record<string, string>;
  services: Record<string, string>;
}

/** Plain description of where a setting applies. */
export function prerequisiteScopeLabel(row: Pick<PrerequisiteRow, 'sector_id' | 'sub_sector_id' | 'category_id' | 'service_id' | 'license_type'>, names: PrerequisiteNames): string {
  const parts: string[] = [];
  if (row.sector_id) parts.push(`Sector: ${names.sectors[row.sector_id] || 'Unknown sector'}`);
  if (row.sub_sector_id) parts.push(`Sub-sector: ${names.subSectors[row.sub_sector_id] || 'Unknown sub-sector'}`);
  if (row.category_id) parts.push(`Category: ${names.categories[row.category_id] || 'Unknown category'}`);
  if (row.service_id) parts.push(`Service: ${names.services[row.service_id] || 'Unknown service'}`);
  if (row.license_type) parts.push(`Licence type: ${row.license_type}`);
  return parts.length ? parts.join(' › ') : 'All licence types of this regulator';
}

export function prerequisiteLabel(key: string): string {
  return (PREREQUISITE_LABELS as Record<string, string>)[key] || key;
}

export function applicabilityLabel(value: string): string {
  return (APPLICABILITY_LABELS as Record<string, string>)[value] || value;
}
