import { auth, defineMcp } from "@lovable.dev/mcp-js";
import getMyAccountTool from "./tools/get-my-account";
import listApplicationsTool from "./tools/list-applications";
import listLicencesTool from "./tools/list-licences";
import listMyNotificationsTool from "./tools/list-my-notifications";

// Vite inlines the stable project ref; the runtime URL may be a proxy and cannot be the issuer.
const projectRef = import.meta.env["VITE_SUPABASE_PROJECT_ID"] ?? "project-ref-unset";

export default defineMcp({
  name: "unified-license-hub",
  title: "Unified-License-Hub",
  version: "0.1.0",
  instructions:
    "Read-only tools for the licensing and regulatory supervision portal. Every tool acts as the signed-in person and returns only records that person may already read in the portal. Nothing can be created, changed, submitted or approved here.",
  auth: auth.oauth.issuer({
    issuer: `https://${projectRef}.supabase.co/auth/v1`,
    acceptedAudiences: "authenticated",
  }),
  tools: [getMyAccountTool, listApplicationsTool, listLicencesTool, listMyNotificationsTool],
});
