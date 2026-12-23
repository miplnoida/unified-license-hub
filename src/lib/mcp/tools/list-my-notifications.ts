import { defineTool } from "@lovable.dev/mcp-js";
import { z } from "zod";
import { readFailure, supabaseForUser } from "../supabase";

export default defineTool({
  name: "list_my_notifications",
  title: "List my notifications",
  description: "List the signed-in person's own in-app notifications, newest first. Reading them here does not mark them as read.",
  inputSchema: {
    unread_only: z.boolean().optional().describe("Return only notifications that have not been read."),
    limit: z.number().int().min(1).max(50).optional().describe("How many to return (default 20, at most 50)."),
  },
  annotations: { readOnlyHint: true, idempotentHint: true, openWorldHint: false },
  handler: async ({ unread_only, limit }, ctx) => {
    if (!ctx.isAuthenticated()) return { content: [{ type: "text", text: "Not signed in." }], isError: true };
    const supabase = supabaseForUser(ctx);
    let query = supabase
      .from("notifications")
      .select("title, message, severity, module, read, action_required, created_at")
      .eq("user_id", ctx.getUserId())
      .is("archived_at", null)
      .order("created_at", { ascending: false })
      .order("id", { ascending: false })
      .limit(limit ?? 20);
    if (unread_only) query = query.eq("read", false);
    const { data, error } = await query;
    if (error) return { content: [{ type: "text", text: readFailure(error) }], isError: true };
    const notifications = (data ?? []).map((n) => ({
      title: n.title ?? null,
      message: n.message ?? null,
      severity: n.severity ?? null,
      module: n.module ?? null,
      read: n.read === true,
      action_required: n.action_required === true,
      created_at: n.created_at ?? null,
    }));
    return { content: [{ type: "text", text: JSON.stringify(notifications) }], structuredContent: { notifications } };
  },
});
