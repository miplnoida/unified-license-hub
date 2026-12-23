import { defineTool } from "@lovable.dev/mcp-js";
import { z } from "zod";
import { readFailure, supabaseForUser } from "../supabase";

export default defineTool({
  name: "list_applications",
  title: "List applications",
  description: "List the licence applications the signed-in person is allowed to read, newest first: number, licence type, status and key dates.",
  inputSchema: {
    status: z.string().min(1).max(40).optional().describe("Only applications with this exact status, for example draft, submitted, in_progress, approved or rejected."),
    limit: z.number().int().min(1).max(50).optional().describe("How many to return (default 20, at most 50)."),
  },
  annotations: { readOnlyHint: true, idempotentHint: true, openWorldHint: false },
  handler: async ({ status, limit }, ctx) => {
    if (!ctx.isAuthenticated()) return { content: [{ type: "text", text: "Not signed in." }], isError: true };
    const supabase = supabaseForUser(ctx);
    let query = supabase
      .from("applications")
      .select("application_number, license_type, status, request_kind, created_at, submitted_at, approved_at, rejected_at")
      .order("created_at", { ascending: false })
      .order("id", { ascending: false })
      .limit(limit ?? 20);
    if (status) query = query.eq("status", status);
    const { data, error } = await query;
    if (error) return { content: [{ type: "text", text: readFailure(error) }], isError: true };
    const applications = (data ?? []).map((a) => ({
      application_number: a.application_number ?? null,
      licence_type: a.license_type ?? null,
      status: a.status ?? null,
      request_kind: a.request_kind ?? null,
      created_at: a.created_at ?? null,
      submitted_at: a.submitted_at ?? null,
      approved_at: a.approved_at ?? null,
      rejected_at: a.rejected_at ?? null,
    }));
    return { content: [{ type: "text", text: JSON.stringify(applications) }], structuredContent: { applications } };
  },
});
