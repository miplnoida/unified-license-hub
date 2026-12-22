/** An applicant detail page is read-only unless opened deliberately for editing. */
export function applicationIsReadOnly(params: URLSearchParams, isInternal: boolean): boolean {
  if (['submitted', 'readonly'].includes(params.get('view') ?? '')) return true;
  if (isInternal) return false;
  return !['edit', 'complete'].includes(params.get('mode') ?? '') && params.get('tab') !== 'request-edit';
}

/** A page opened through an explicit View link stays read-only for every owner action. */
function isExplicitView(params: URLSearchParams): boolean {
  return ['submitted', 'readonly'].includes(params.get('view') ?? '');
}

/**
 * Answering an information request is not editing the application's answers: the owner may
 * answer from any link to the application (dashboard, notification, list) unless the page was
 * opened as an explicit read-only View. The server still decides who may respond.
 */
export function applicationRfiCanRespond(params: URLSearchParams, isOwner: boolean, canEdit: boolean | undefined): boolean {
  if (isExplicitView(params)) return false;
  return isOwner && canEdit === true;
}

/**
 * Lodging an appeal against a refusal is not editing the application either: the owner may lodge
 * from the "Lodge an appeal" link and any ordinary link, but not from an explicit read-only View.
 * The server still decides who may appeal and whether the appeal period is open.
 */
export function applicationCanLodgeAppeal(params: URLSearchParams, isOwner: boolean): boolean {
  return isOwner && !isExplicitView(params);
}

/** The review workspace belongs only to internal staff, never external applicants. */
export function applicationCanViewReview(isInternal: boolean): boolean {
  return isInternal;
}

/** Do not discard a staff deep link before the canonical audience has resolved. */
export function applicationShouldLeaveStaffTab(activeTab: string, isInternal: boolean, portalLoading: boolean, audienceLoading: boolean): boolean {
  return activeTab === 'workflow' && !portalLoading && !audienceLoading && !isInternal;
}

/** An absent action panel is not a missing tab or permission to start a workflow. */
export function applicationReviewUnavailableMessage(status: string, submittedAt: string | null): string {
  if (['approved', 'rejected', 'cancelled', 'withdrawn'].includes(status)) {
    return 'This application is closed. No further review action is available here.';
  }
  if (!submittedAt && ['draft', 'in_progress'].includes(status)) {
    return 'This application has not been submitted. Review actions become available after submission.';
  }
  return 'No review action is currently available for this application. Existing workflow and permission requirements still apply.';
}

/** Paying an outstanding fee does not reopen the application's saved answers. */
export function applicationCanInitiatePayment(isOwner: boolean, status: string): boolean {
  return isOwner && !['cancelled', 'withdrawn', 'rejected'].includes(status);
}
/**
 * A closed application (approved, rejected, withdrawn or cancelled) already says what happened to
 * it; the "submitted or paid for, cannot be edited" notice is for applications still in progress.
 */
export function applicationIsClosed(status: string | null | undefined): boolean {
  return ['approved', 'rejected', 'withdrawn', 'cancelled'].includes(String(status ?? '').toLowerCase());
}
