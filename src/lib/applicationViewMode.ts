/** An applicant detail page is read-only unless opened deliberately for editing. */
export function applicationIsReadOnly(params: URLSearchParams, isInternal: boolean): boolean {
  if (['submitted', 'readonly'].includes(params.get('view') ?? '')) return true;
  if (isInternal) return false;
  return !['edit', 'complete'].includes(params.get('mode') ?? '') && params.get('tab') !== 'request-edit';
}

/** The review workspace belongs only to internal staff, never external applicants. */
export function applicationCanViewReview(isInternal: boolean, workflowAvailable: boolean): boolean {
  return isInternal && workflowAvailable;
}

/** Paying an outstanding fee does not reopen the application's saved answers. */
export function applicationCanInitiatePayment(isOwner: boolean, status: string): boolean {
  return isOwner && !['cancelled', 'withdrawn', 'rejected'].includes(status);
}