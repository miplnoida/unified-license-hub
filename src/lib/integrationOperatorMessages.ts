/**
 * Plain wording for refusals from the integration retry and licence set-up
 * recovery commands. The server answers with short codes; nobody should have
 * to read one on screen.
 */
const MESSAGES: Array<[RegExp, string]> = [
  [/not_authorized_integration_retry|not_authorized_provisioning_tasks/i, 'Your role does not allow this action. It needs the right to manage integrations or edit settings.'],
  [/justification_required/i, 'Enter a reason of at least 5 characters.'],
  [/retry_item_not_found/i, 'This retry item no longer exists. Refresh the list.'],
  [/dead_letter_not_found/i, 'This failed item no longer exists. Refresh the list.'],
  [/provisioning_task_not_found/i, 'This licence set-up job no longer exists. Refresh the list.'],
  [/provisioning_task_not_replayable/i, 'Only a failed job can be run again. This one is already waiting, running or completed.'],
  [/unknown_worker/i, 'That background job cannot be started from here.'],
  [/worker_start_failed/i, 'The background job could not be started. Try again in a minute.'],
];

export function integrationOperatorMessage(error: unknown): string {
  const raw =
    error instanceof Error ? error.message
      : typeof error === 'object' && error && 'message' in error ? String((error as { message: unknown }).message)
        : String(error ?? '');
  for (const [pattern, text] of MESSAGES) if (pattern.test(raw)) return text;
  return 'The action could not be completed. Refresh the list and try again.';
}
