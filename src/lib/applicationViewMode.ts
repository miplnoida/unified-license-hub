/** An applicant detail page is read-only unless opened deliberately for editing. */
export function applicationIsReadOnly(params: URLSearchParams, isInternal: boolean): boolean {
  if (['submitted', 'readonly'].includes(params.get('view') ?? '')) return true;
  if (isInternal) return false;
  return !['edit', 'complete'].includes(params.get('mode') ?? '') && params.get('tab') !== 'request-edit';
}

/**
 * Answering an information request is not editing the application's answers: the owner may
 * answer from any link to the application (dashboard, notification, list) unless the page was
 * opened as an explicit read-only View. The server still decides who may respond.
 */
export function applicationRfiCanRespond(params: URLSearchParams, isOwner: boolean, canEdit: boolean | undefined): boolean {
  if (['submitted', 'readonly'].includes(params.get('view') ?? '')) return false;
  return isOwner && canEdit === true;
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