/** Plain wording for refusals from the My Work assignment command. */
export function workAssignmentMessage(error: unknown): string {
  const raw =
    error instanceof Error ? error.message
      : typeof error === 'object' && error && 'message' in error ? String((error as { message: unknown }).message)
        : String(error ?? '');
  if (/not_found/i.test(raw)) return 'This item is no longer open, or it is outside your access. Refresh the list.';
  if (/pass on your own work; taking or assigning/i.test(raw)) {
    return 'You can pass on your own work. Taking or assigning other work needs a supervisor.';
  }
  if (/not an internal staff member/i.test(raw)) return 'Choose an internal staff member.';
  if (/team is not active/i.test(raw)) return 'The chosen team is not active.';
  if (/note of at least 5/i.test(raw)) return 'Add a note of at least 5 characters when passing work to someone else.';
  if (/officer or a team must be supplied/i.test(raw)) return 'Choose who should own this item.';
  if (/not_authorized/i.test(raw)) return 'Your role does not allow assigning this work.';
  return 'The item could not be assigned. Refresh the list and try again.';
}
