/** An applicant detail page is read-only unless opened deliberately for editing. */
export function applicationIsReadOnly(params: URLSearchParams, isInternal: boolean): boolean {
  if (['submitted', 'readonly'].includes(params.get('view') ?? '')) return true;
  if (isInternal) return false;
  return !['edit', 'complete'].includes(params.get('mode') ?? '') && params.get('tab') !== 'request-edit';
}

/** The lifecycle workspace belongs only to internal staff, never external applicants. */
export function applicationCanViewCurrentStep(isInternal: boolean, workflowAvailable: boolean): boolean {
  return isInternal && workflowAvailable;
}