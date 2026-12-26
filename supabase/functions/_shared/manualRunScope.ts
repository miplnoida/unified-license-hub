// A sweep started by a signed-in person covers only the records that person may read; the
// schedule covers everything. The database's own access rule decides, record by record.
interface Rpc {
  // deno-lint-ignore no-explicit-any
  rpc(fn: string, args: Record<string, unknown>): PromiseLike<{ data: any; error: unknown }>;
}

/** Rows the person may read. `args` names the rule's arguments for a row; null means the row names no record and is left to the schedule. */
export async function rowsForPerson<T>(
  admin: Rpc, personId: string | null, rows: T[], rule: string, args: (row: T) => Record<string, unknown> | null,
): Promise<T[]> {
  if (!personId) return rows;
  const answers = new Map<string, Promise<boolean>>();
  const ask = (a: Record<string, unknown>) => {
    const key = JSON.stringify(a);
    if (!answers.has(key)) {
      answers.set(key, Promise.resolve(admin.rpc(rule, { _user: personId, ...a })).then(({ data, error }) => !error && data === true, () => false));
    }
    return answers.get(key)!;
  };
  const kept: T[] = [];
  for (const row of rows) {
    const a = args(row);
    if (a && await ask(a)) kept.push(row);
  }
  return kept;
}
