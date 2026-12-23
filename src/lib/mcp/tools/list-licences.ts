import { defineTool } from "@lovable.dev/mcp-js";
import { z } from "zod";
import { readFailure, supabaseForUser } from "../supabase";

export default defineTool({
  name: "list_licences",
  title: "List licences",
  description: "List the licences the signed-in person is allowed to read: number, type, status and validity dates. Licence conditions are not included.",
  inputSchema: {
    status: z.string().min(1).max(40).optional().describe("Only licences with this exact status, for example active, suspended or expired."),
    limit: z.number().int().min(1).max(50).optional().describe("How many to return (default 20, at most 50)."),
  },
  annotations: { readOnlyHint: true, idempotentHint: true, openWorldHint: false },
  handler: async ({ status, limit }, ctx) => {
    if (!ctx.isAuthenticated()) return { content: [{ type: "text", text: "Not signed in." }], isError: true };
    const supabase = supabaseForUser(ctx);
    let query = supabase
      .from("licenses")
      .select("license_number, license_type, status, issued_at, valid_from, valid_until")
      .order("issued_at", { ascending: false, nullsFirst: false })
      .order("id", { ascending: false })
      .limit(limit ?? 20);
    if (status) query = query.eq("status", status);
    const { data, error } = await query;
    if (error) return { content: [{ type: "text", text: readFailure(error) }], isError: true };
    const licences = (data ?? []).map((l) => ({
      licence_number: l.license_number ?? null,
      licence_type: l.license_type ?? null,
      status: l.status ?? null,
      issued_at: l.issued_at ?? null,
      valid_from: l.valid_from ?? null,
      valid_until: l.valid_until ?? null,
    }));
    return { content: [{ type: "text", text: JSON.stringify(licences) }], structuredContent: { licences } };
  },
});
