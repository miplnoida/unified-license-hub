import { defineTool } from "@lovable.dev/mcp-js";
import { readFailure, supabaseForUser } from "../supabase";

export default defineTool({
  name: "get_my_account",
  title: "Get my account",
  description: "Show the signed-in person's own account: name, email and account status.",
  inputSchema: {},
  annotations: { readOnlyHint: true, idempotentHint: true, openWorldHint: false },
  handler: async (_args, ctx) => {
    if (!ctx.isAuthenticated()) return { content: [{ type: "text", text: "Not signed in." }], isError: true };
    const supabase = supabaseForUser(ctx);
    const { data, error } = await supabase
      .from("profiles")
      .select("full_name, email, status")
      .eq("id", ctx.getUserId())
      .maybeSingle();
    if (error) return { content: [{ type: "text", text: readFailure(error) }], isError: true };
    const account = {
      name: data?.full_name ?? null,
      email: data?.email ?? ctx.getUserEmail() ?? null,
      status: data?.status ?? null,
    };
    return { content: [{ type: "text", text: JSON.stringify(account) }], structuredContent: { account } };
  },
});
