/** Overdue reminders repeat on the day after the due date and every seventh day after that. */
export function isOverdueReminderDay(daysLeft: number): boolean {
  return daysLeft < 0 && (-daysLeft - 1) % 7 === 0;
}

/** The notices kept for a decision after the jobs were repaired; while one is held, its record is not chased automatically. */
export async function heldNoticeIds(
  // deno-lint-ignore no-explicit-any
  admin: any,
  eventKey: string,
): Promise<Set<string>> {
  const { data, error } = await admin
    .from("scheduled_notice_holds").select("entity_id").eq("event_key", eventKey).eq("status", "held");
  if (error) throw new Error(`held notices could not be read: ${error.message}`);
  return new Set(((data ?? []) as Array<{ entity_id: string }>).map((r) => String(r.entity_id)));
}
