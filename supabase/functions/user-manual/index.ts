import { secondFactorRefusal } from "../_shared/secondFactorGate.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { corsHeaders } from "npm:@supabase/supabase-js@2/cors";
import { visibleTo, staffOnly } from "./audience.ts";
import { PERSONAS } from "./content/personas.ts";
import { PROCESS_SECTIONS, NARRATIVE_SECTIONS } from "./content/sections.ts";
import { ENTITY_360_SECTIONS, E360_GROUP_DOCS } from "./content/entity360.ts";
import { AI_SURFACES, AI_SURFACE_CENSUS, AUTOMATION_CLASSIFICATION, AI_MUST_NOT_CLAIM } from "./content/aiSurfaces.ts";
import { JOURNEYS } from "./content/journeys.ts";
import { DEMO_SCRIPTS, AI_DEMO_SCENARIOS } from "./content/demoPlaybook.ts";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });

const EMPTY_CENSUS = {
  governedSurfaces: "-", activeSurfaces: "-", advisoryClassification: "-", authoritativeWritePath: "-", recordedAt: "-",
};

// Manual chapters for the signed-in caller. Staff-only chapters are returned only
// when the database confirms the caller is internal staff.
Deno.serve(async (req) => {
  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });

  const authHeader = req.headers.get("Authorization") || "";
  if (!authHeader.startsWith("Bearer ")) return json({ error: "Unauthorized" }, 401);

  const userClient = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? "",
    { global: { headers: { Authorization: authHeader } } },
  );
  const token = authHeader.replace(/^Bearer\s+/i, "").trim();
  const { data: claimsData, error: claimsError } = await userClient.auth.getClaims(token);
  const userId = !claimsError && claimsData?.claims?.sub ? String(claimsData.claims.sub) : "";
  if (!userId) return json({ error: "Unauthorized" }, 401);

  // Anything other than a positive answer is treated as not staff.
  let internal = false;
  try {
    const { data, error } = await userClient.rpc("is_internal_staff", { _user_id: userId });
    internal = !error && data === true;
  } catch {
    internal = false;
  }

  return json({
    internal,
    PERSONAS: visibleTo(PERSONAS, internal),
    PROCESS_SECTIONS: visibleTo(PROCESS_SECTIONS, internal),
    NARRATIVE_SECTIONS: visibleTo(NARRATIVE_SECTIONS, internal),
    JOURNEYS: visibleTo(JOURNEYS, internal),
    ENTITY_360_SECTIONS: staffOnly(ENTITY_360_SECTIONS, [], internal),
    E360_GROUP_DOCS: staffOnly(E360_GROUP_DOCS, [], internal),
    AI_SURFACES: staffOnly(AI_SURFACES, [], internal),
    AI_SURFACE_CENSUS: staffOnly(AI_SURFACE_CENSUS, EMPTY_CENSUS, internal),
    AUTOMATION_CLASSIFICATION: staffOnly(AUTOMATION_CLASSIFICATION, [], internal),
    AI_MUST_NOT_CLAIM: staffOnly(AI_MUST_NOT_CLAIM, [], internal),
    AI_DEMO_SCENARIOS: staffOnly(AI_DEMO_SCENARIOS, [], internal),
    DEMO_SCRIPTS: staffOnly(DEMO_SCRIPTS, [], internal),
  });
});
