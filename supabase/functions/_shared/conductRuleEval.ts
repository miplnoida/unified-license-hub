/** Conduct monitoring rules that measure complaints: which are due, what they count, and whether the limit is met. */
// deno-lint-ignore no-explicit-any
type Any = any;

export interface ComplaintRow {
  id: string; licensee_id: string | null; product_id: string | null; channel_id: string | null;
  complaint_type_id?: string | null; status: string; created_at: string;
}
export interface Evaluation {
  matched: boolean; entity_id: string | null; product_id: string | null; metrics: Record<string, unknown>;
}

const PERIOD_HOURS: Record<string, number> = { daily: 23, weekly: 7 * 24 - 1, monthly: 28 * 24 };
const FINISHED = new Set(["closed", "resolved", "withdrawn", "rejected", "dismissed"]);

/** A scheduled start happens every hour; a rule runs only when its own period has passed since its last good run. */
export function ruleIsDue(frequency: string | null | undefined, lastSuccess: string | null, now: Date): boolean {
  if (frequency === "on_demand") return false;
  const hours = PERIOD_HOURS[String(frequency ?? "daily")] ?? PERIOD_HOURS.daily;
  return !lastSuccess || now.getTime() - new Date(lastSuccess).getTime() >= hours * 3_600_000;
}

export function meets(value: number, operator: string, threshold: number): boolean {
  switch (operator) {
    case ">": return value > threshold;
    case "=": return value === threshold;
    case "<": return value < threshold;
    case "<=": return value <= threshold;
    default: return value >= threshold;
  }
}

/** The saved columns win over the older free-form definition. */
export function ruleSettings(rule: Any) {
  const d = rule.definition || {};
  return {
    metric: String(rule.metric ?? d.metric ?? ""),
    operator: String(rule.comparison_operator ?? d.op ?? ">="),
    threshold: Number(rule.threshold_value ?? d.threshold ?? 5),
    windowDays: Number(rule.lookback_days ?? d.window_days ?? 30),
  };
}

const COUNTED_METRICS = ["open_complaints_rolling", "complaints_by_channel", "post_remediation_complaint_count", "repeat_complaint_count"];
export const supportsMetric = (metric: string) => COUNTED_METRICS.includes(metric);

/**
 * Counts complaints per institution (and per product, channel or issue where the measure needs it).
 * `remediatedAt` is when each institution last completed a conduct action.
 */
export function evaluateComplaintMetric(rule: Any, complaints: ComplaintRow[], remediatedAt: Map<string, string>, now: Date): Evaluation[] {
  const { metric, operator, threshold, windowDays } = ruleSettings(rule);
  if (!supportsMetric(metric)) throw new Error(`This rule measures "${metric}", which cannot be calculated.`);
  const since = now.getTime() - windowDays * 86_400_000;
  const groups = new Map<string, { entity: string; product: string | null; detail: string | null; count: number }>();
  for (const c of complaints) {
    if (!c.licensee_id || new Date(c.created_at).getTime() < since) continue;
    let product: string | null = null;
    let detail: string | null = null;
    if (metric === "open_complaints_rolling") {
      if (FINISHED.has(c.status)) continue;
      if (rule.scope === "product") { if (!c.product_id) continue; product = c.product_id; }
    } else if (metric === "complaints_by_channel") {
      if (!c.channel_id) continue;
      detail = c.channel_id;
    } else if (metric === "repeat_complaint_count") {
      if (!c.complaint_type_id) continue;
      detail = c.complaint_type_id;
    } else {
      const done = remediatedAt.get(c.licensee_id);
      if (!done || new Date(c.created_at) <= new Date(done)) continue;
    }
    const key = `${c.licensee_id}|${product ?? ""}|${detail ?? ""}`;
    const g = groups.get(key) ?? { entity: c.licensee_id, product, detail, count: 0 };
    g.count++;
    groups.set(key, g);
  }
  return [...groups.values()].map((g) => ({
    matched: meets(g.count, operator, threshold),
    entity_id: g.entity,
    product_id: g.product,
    metrics: { metric, count: g.count, threshold, operator, window_days: windowDays, ...(g.detail ? { group: g.detail } : {}) },
  }));
}
