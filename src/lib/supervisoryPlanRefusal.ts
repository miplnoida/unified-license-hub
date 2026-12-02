/**
 * Plain-language reason shown when the governed supervisory plan creation
 * (`supervisory_plan_create`) is refused or fails.
 */
export function describeSupervisoryPlanRefusal(raw?: string | null): string {
  const message = (raw ?? '').trim();
  if (!message) return 'The supervisory plan could not be created. Please try again.';
  if (/forbidden|not[_ ]authori[sz]ed|permission|insufficient|42501/i.test(message)) {
    return 'You do not have permission to create a supervisory plan.';
  }
  if (/scope|out[_ ]of[_ ]/i.test(message)) {
    return 'This institution is outside your supervisory responsibilities, so a plan cannot be created for it.';
  }
  if (/not_found/i.test(message)) return 'This institution could not be found.';
  if (/legacy_path_retired/i.test(message)) return 'This action is no longer available. Please refresh the page.';
  return message;
}
