/**
 * Licence Action History entries.
 *
 * `license_actions` only stores what the regulator does after issue
 * (renewal, variation, suspension, reinstatement, surrender). The issue itself
 * is not a stored action, so a new licence used to show an empty history. The
 * "Licence issued" line is read from the licence's own issue date — it is
 * never written back as a record.
 */
export interface LicenceHistoryAction {
  id: string;
  action_type: string;
  created_at: string;
  old_status?: string | null;
  new_status?: string | null;
  reason?: string | null;
  form_response_id?: string | null;
}

export interface LicenceHistoryEntry extends LicenceHistoryAction {
  /** True for the line derived from the licence's issue date. */
  issued?: boolean;
}

export const LICENCE_ISSUED_ENTRY_ID = 'licence-issued';
export const LICENCE_ISSUED_LABEL = 'Licence issued';

export const LICENCE_HISTORY_EMPTY_APPLICANT =
  'Nothing else has happened on this licence yet. Renewals, changes, suspensions and other regulator decisions will be listed here.';
export const LICENCE_HISTORY_EMPTY_STAFF =
  'No renewal, variation, suspension or other lifecycle action has been recorded on this licence yet.';

export const LICENCE_CONDITIONS_EMPTY_APPLICANT =
  'The regulator has not attached any conditions to this licence, so there is nothing you need to do here. If a condition is added later, it will appear here with its due date.';
export const LICENCE_CONDITIONS_EMPTY_STAFF =
  'No conditions are attached to this licence. Conditions are optional and are added from the Conditions tab of the approved application.';

/** Shown on the application's Conditions tab, where staff add conditions. */
export const LICENCE_CONDITIONS_EMPTY_STAFF_HERE =
  'No conditions are attached to this licence. Conditions are optional; add one here only if the approval depends on it.';

/** Newest first, always ending with the issue of the licence when its date is known. */
export function licenceHistoryEntries(
  license: { issued_at?: string | null } | null | undefined,
  actions: LicenceHistoryAction[],
): LicenceHistoryEntry[] {
  const entries: LicenceHistoryEntry[] = [...actions];
  if (license?.issued_at) {
    entries.push({
      id: LICENCE_ISSUED_ENTRY_ID,
      action_type: LICENCE_ISSUED_LABEL,
      created_at: license.issued_at,
      issued: true,
    });
  }
  return entries;
}
