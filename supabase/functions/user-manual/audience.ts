// Pure audience filter for manual chapters. The caller's audience is decided by
// the database (`is_internal_staff`), never by anything the browser sends.

export type Audience = "internal" | "external" | "any" | undefined;

/** Staff see everything; everyone else sees only entries not marked staff-only. */
export function visibleTo<T extends { audience?: Audience }>(items: readonly T[], internal: boolean): T[] {
  return items.filter((item) => internal || item.audience !== "internal");
}

/** Whole staff-only chapters (Entity 360, AI control, demo playbook). */
export function staffOnly<T>(value: T, empty: T, internal: boolean): T {
  return internal ? value : empty;
}
