// E3-N6 (temporary, certification window): failed notices that originate from QA
// activity must not raise external system-health alerts. Genuine failures are
// counted exactly as before. A row whose origin cannot be established is neither
// counted towards an external alert nor dropped: it is reported as `unclassified`.
export type FailureRow = { channel?: string | null; error?: string | null; entity_type?: string | null; entity_id?: string | null; payload?: unknown };
export type Partition<T> = { genuine: T[]; qa: T[]; unclassified: T[] };

export async function partitionFailures<T extends FailureRow>(
  rows: T[],
  isQa: (row: T) => Promise<boolean>,
): Promise<Partition<T>> {
  const out: Partition<T> = { genuine: [], qa: [], unclassified: [] };
  for (const r of rows) {
    try {
      (await isQa(r) ? out.qa : out.genuine).push(r);
    } catch (_e) {
      out.unclassified.push(r);
    }
  }
  return out;
}
