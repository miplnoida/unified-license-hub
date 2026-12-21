/**
 * Institution change proposals: screen-side checks and the evidence upload.
 * The server command `entity_change_propose` repeats every check and is the
 * boundary; these only place messages beside the fields.
 */
import { supabase } from '@/integrations/supabase/client';
import { accessCheckedFileUrl } from '@/lib/accessCheckedFile';
import { uploadContentError } from '@/lib/uploadRules';

export const CHANGE_EVIDENCE_BUCKET = 'entity-change-evidence';

export type ProposeChangeKind = 'REGISTERED_ADDRESS' | 'OWNERSHIP';

export interface ProposeChangeValues {
  kind: ProposeChangeKind;
  address: string;
  ownerName: string;
  ownerKind: 'PERSON' | 'ORGANIZATION';
  economic: string;
  voting: string;
  summary: string;
  fileCount: number;
}

export type ProposeChangeErrors = Partial<Record<'address' | 'ownerName' | 'economic' | 'voting' | 'summary' | 'evidence', string>>;

const PERCENT = /^[0-9]{1,3}(\.[0-9]{1,4})?$/;
const PERSON_NAME = /^\p{L}[\p{L} .'-]*$/u;

export function proposeChangeErrors(v: ProposeChangeValues, currentAddress?: string | null): ProposeChangeErrors {
  const e: ProposeChangeErrors = {};
  if (v.kind === 'REGISTERED_ADDRESS') {
    const address = v.address.trim();
    if (!address) e.address = 'Enter the new registered address.';
    else if (currentAddress && currentAddress.trim().toLowerCase() === address.toLowerCase()) {
      e.address = 'The new address is the same as the current registered address.';
    }
  } else {
    const name = v.ownerName.trim();
    if (!name) e.ownerName = 'Enter the owner name.';
    else if (v.ownerKind === 'PERSON' && !PERSON_NAME.test(name)) {
      e.ownerName = "A person's name may contain letters, spaces, hyphens, apostrophes and full stops only.";
    }
    const economic = v.economic.trim();
    if (!PERCENT.test(economic) || Number(economic) <= 0 || Number(economic) > 100) {
      e.economic = 'Enter a number above 0 and up to 100.';
    }
    const voting = v.voting.trim();
    if (!PERCENT.test(voting) || Number(voting) > 100) e.voting = 'Enter a number from 0 to 100.';
  }
  if (!v.summary.trim()) e.summary = 'Enter the reason for the change.';
  if (v.fileCount < 1) e.evidence = 'Attach a supporting document.';
  return e;
}

export async function uploadChangeEvidence(entityId: string, file: File): Promise<string> {
  if (file.size > 20 * 1024 * 1024) throw new Error('File must be 20 MB or smaller.');
  const formatError = await uploadContentError(file);
  if (formatError) throw new Error(formatError);
  const safe = file.name.replace(/[^\w.-]+/g, '_');
  const path = `${entityId}/${crypto.randomUUID()}-${safe}`;
  const { error } = await supabase.storage.from(CHANGE_EVIDENCE_BUCKET).upload(path, file, { upsert: false });
  if (error) throw new Error(error.message);
  return path;
}

/** In-page address for a supporting document the caller may read. */
export async function loadChangeEvidence(path: string): Promise<string> {
  const { data, error } = await accessCheckedFileUrl(CHANGE_EVIDENCE_BUCKET, path);
  if (error || !data?.signedUrl) throw new Error(error?.message || 'This file is not available.');
  return data.signedUrl;
}

/** Reads a change item's proposed or current value as short text for reviewers. */
export function changeValueText(value: Record<string, any> | null | undefined): string {
  if (!value || Object.keys(value).length === 0) return '—';
  if (typeof value.value_text === 'string') return value.value_text;
  if (typeof value.name === 'string' && !value.owner_name) return value.name;
  if (value.owner_name || value.owner_party_id) {
    const parts = [
      value.owner_name ? `${value.owner_name}${value.owner_kind ? ` (${value.owner_kind === 'PERSON' ? 'person' : 'organisation'})` : ''}` : 'Recorded owner',
      value.owned_name ? `in ${value.owned_name}` : null,
      value.economic_interest_percentage != null ? `economic ${value.economic_interest_percentage}%` : null,
      value.voting_rights_percentage != null ? `voting ${value.voting_rights_percentage}%` : null,
      value.is_controller === true ? 'controller' : null,
      value.is_ubo === true ? 'beneficial owner' : null,
    ].filter(Boolean);
    return parts.join(', ');
  }
  return JSON.stringify(value);
}
