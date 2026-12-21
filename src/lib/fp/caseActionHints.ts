/**
 * Why a Fit & Proper case action is switched off, and where to go to unlock it.
 * The server decides `enabled`; this only explains the prerequisite so an
 * officer is never left with a greyed-out button and no next step.
 */
export interface CaseActionHint {
  message: string;
  /** Workspace section that resolves it, when it is on this page. */
  section?: 'committee' | 'declaration' | 'conditions';
  /** Other screen that resolves it. */
  href?: string;
  linkLabel?: string;
}

export function caseActionHint(action: { code: string; enabled: boolean }): CaseActionHint | null {
  if (action.enabled) return null;
  switch (action.code) {
    case 'awaiting_committee':
      return {
        message: 'Refer to committee becomes available once a committee is assigned to this case.',
        section: 'committee',
        linkLabel: 'Assign a committee',
      };
    case 'determined':
      return {
        message: 'Record determination becomes available once the determination has been recorded for this case.',
        href: '/fpa/determinations',
        linkLabel: 'Open determinations',
      };
    case 'submit':
      return {
        message: 'The declaration has not been received yet.',
        section: 'declaration',
        linkLabel: 'Open declaration',
      };
    case 'closed':
      return {
        message: 'The case can be closed once its determination conditions are no longer open.',
        section: 'conditions',
        linkLabel: 'Open conditions',
      };
    default:
      return { message: 'This action is not available at the current stage.' };
  }
}

/** Shown where a user can work the case but may not assign its committee. */
export const COMMITTEE_ASSIGN_NOTE =
  'A committee is assigned by a user who manages Fit & Proper committees, such as a Fit & Proper Supervisor.';
