{
  "agent_security_v2": {
    "completion_status": "incomplete",
    "findings": [
      {
        "id": "CLIENT_SIDE_AUTH",
        "internal_id": "lov_finding_03e3e8b5c590ecbb",
        "category": "access_control",
        "name": "Workflow staff can falsely complete legal review",
        "description": "Any application workflow staff member can mark a referral complete without a legal opinion, so appeal records can falsely show that legal oversight happened.",
        "details": "Entry: A signed-in user with application workflow-action or edit permission can insert a referral and choose its initial status; the insert rule checks the actor and permission but does not validate status or require legal review.\nOperation: Directly insert a referral with status set to returned or completed, without an associated legal opinion.\nImpact: Insert policy checks only referred_by and workflow_action/edit permission, so status is caller-chosen on INSERT; the opinion gate is registered BEFORE UPDATE only, so a 'completed' row with no legal note can be created. appeal_case_file_status reports legal_review satisfied for returned/completed/closed and AppealPanelSection renders it satisfied.\n\nLocation: public.application_legal_referrals",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T14:11:51.492248132Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in user with application workflow-action or edit permission can insert a referral and choose its initial status; the insert rule checks the actor and permission but does not validate status or require legal review.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260807125000_6775b212-49e2-45bb-ae6d-b65283cc3afe.sql"
                  },
                  "region": {
                    "endLine": 457,
                    "startColumn": 1,
                    "startLine": 448
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260807125000_6775b212-49e2-45bb-ae6d-b65283cc3afe.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 431
                  }
                }
              }
            ],
            "impact": "Insert policy checks only referred_by and workflow_action/edit permission, so status is caller-chosen on INSERT; the opinion gate is registered BEFORE UPDATE only, so a 'completed' row with no legal note can be created. appeal_case_file_status reports legal_review satisfied for returned/completed/closed and AppealPanelSection renders it satisfied.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/appeals/AppealPanelSection.tsx"
                  },
                  "region": {
                    "endColumn": 73,
                    "endLine": 164,
                    "snippet": {
                      "text": "i.satisfied\n                  ? \u003cCheckCircle2 className=\"h-4 w-4 text-emerald-600\" /\u003e\n                  : \u003cCircle className=\"h-4 w-4 text-muted-foreground\" /\u003e"
                    },
                    "startColumn": 18,
                    "startLine": 162
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Directly insert a referral with status set to returned or completed, without an associated legal opinion.",
            "operation_kind": "assignment",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260807125000_6775b212-49e2-45bb-ae6d-b65283cc3afe.sql"
                  },
                  "region": {
                    "endLine": 434,
                    "startColumn": 1,
                    "startLine": 434
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Users can award themselves a role, money, or a win",
          "control_id": "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1",
          "control_ids": [
            "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1"
          ],
          "control_threat": "The caller supplies the answer and the server records it, so a user awards themselves privilege, money, or a win.\n",
          "control_title": "Decisions that grant value or privilege derive from server state",
          "finding_family_key": "supabase/migrations/20260807125000_6775b212-49e2-45bb-ae6d-b65283cc3afe.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260807125000_6775b212-49e2-45bb-ae6d-b65283cc3afe.sql"
                },
                "region": {
                  "endLine": 434,
                  "startColumn": 1,
                  "startLine": 434
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "d049f23efed45371616c6fb7408f4fd53f9710484526b87b125d26c2a386557c",
            "lovable/astImpactContext/v1": "32e154721c5657d7d7758a03be67ff0fa011f59b1ce0d7254ad7c93251390a2a",
            "lovable/astImpactSymbol/v1": "e6dc0d3d9e173f9f82b76df0c43a3c7f643c2b4dcb7b390a3c85773031066911",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_03e3e8b5c590ecbb",
            "lovable/previousScanIdentity/v1": "lov_finding_03e3e8b5c590ecbb",
            "lovable/primaryLocation/v1": "b3df906265660d50df10392d9201e5c005dfb6ac35cf4b1cbe10b186ffa9c91a",
            "lovable/unconfirmedRescans/v1": "1",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "public.application_legal_referrals",
          "subject_kind": "object"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_05ddc09693c62de3",
        "category": "abusable_endpoints",
        "name": "Signed-in users can email arbitrary recipients",
        "description": "The authenticated endpoint accepts caller-supplied notification overrides and uses service credentials to send to a caller-chosen email address.",
        "details": "Entry: A caller with any valid signed-in JWT passes the endpoint guard (lines 1027–1045). The request may set action_notification_override, recipient_type=\"custom_email\", recipient_config.email, and body_override (lines 1243–1251); custom_email becomes a direct email recipient (lines 450–453).\nOperation: admin.functions.invoke(\"send-notification\", ...) sends the resolved recipient and request-rendered email content\nImpact: The handler invokes send-notification with the service-role client and the caller-chosen address, subject and body, which sends through the configured provider to that external inbox.\n\nLocation: supabase/functions/dispatch-notification-event/index.ts",
        "level": "error",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T12:07:29.410706032Z",
        "metadata": {
          "attack_path": {
            "entry": "A caller with any valid signed-in JWT passes the endpoint guard (lines 1027–1045). The request may set action_notification_override, recipient_type=\"custom_email\", recipient_config.email, and body_override (lines 1243–1251); custom_email becomes a direct email recipient (lines 450–453).",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "startColumn": 31,
                    "startLine": 1039
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 1246
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 450
                  }
                }
              }
            ],
            "impact": "The handler invokes send-notification with the service-role client and the caller-chosen address, subject and body, which sends through the configured provider to that external inbox.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "endColumn": 18,
                    "endLine": 1609,
                    "snippet": {
                      "text": "await admin.functions.invoke(\"send-notification\", {\n                body: {\n                  type: \"email\",\n                  to: email,\n                  subject: emailSubject,\n                  body: emailBody,\n                  html: emailHtml,\n                  dispatch_log_id: logId,\n                },\n              });"
                    },
                    "startColumn": 15,
                    "startLine": 1600
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "endColumn": 17,
                    "endLine": 1609,
                    "snippet": {
                      "text": "admin.functions.invoke(\"send-notification\", {\n                body: {\n                  type: \"email\",\n                  to: email,\n                  subject: emailSubject,\n                  body: emailBody,\n                  html: emailHtml,\n                  dispatch_log_id: logId,\n                },\n              })"
                    },
                    "startColumn": 21,
                    "startLine": 1600
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "admin.functions.invoke(\"send-notification\", ...) sends the resolved recipient and request-rendered email content",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "endColumn": 3,
                    "endLine": 1711,
                    "snippet": {
                      "text": "Deno.serve(async (req) =\u003e {\n  if (req.method === \"OPTIONS\") return new Response(\"ok\", { headers: corsHeaders });\n\n  // Accept either a worker/cron invocation (service key or worker token) OR a\n  // signed-in user session — the client fires business events (submissions,\n  // payments, screening, appeals) through this dispatcher with its user JWT.\n  const __workerGate = requireWorkerInvocation(req);\n  if (!__workerGate.ok) {\n    const authHeader = req.headers.get(\"Authorization\") || \"\";\n    let authorizedUser = false;\n    if (authHeader.startsWith(\"Bearer \")) {\n      try {\n        const userClient = createClient(\n          Deno.env.get(\"SUPABASE_URL\")!,\n          Deno.env.get(\"SUPABASE_ANON_KEY\") ?? Deno.env.get(\"SUPABASE_PUBLISHABLE_KEY\") ?? \"\",\n          { global: { headers: { Authorization: authHeader } } },\n        );\n        const token = authHeader.replace(/^Bearer\\s+/i, \"\").trim();\n        const { data, error } = await userClient.auth.getClaims(token);\n        authorizedUser = !error \u0026\u0026 !!data?.claims?.sub;\n      } catch {\n        authorizedUser = false;\n      }\n    }\n    if (!authorizedUser) return __workerGate.response;\n  }\n\n  const summary: Record\u003cstring, any\u003e = { sent: 0, skipped: 0, failed: 0, recipients: 0 };\n  try {\n    const supabaseUrl = Deno.env.get(\"SUPABASE_URL\")!;\n    const serviceKey = Deno.env.get(\"SUPABASE_SERVICE_ROLE_KEY\")!;\n    const admin = createClient(supabaseUrl, serviceKey);\n\n    // `reminder_window` (e.g. \"30d\", \"15d\", \"1d\", \"0d\") makes dedupe per-window for cron-driven reminders.\n    const { event_key, entity_type, entity_id, payload, reminder_window } = await req.json();\n    if (!event_key) {\n      return new Response(JSON.stringify({ error: \"event_key required\" }), {\n        status: 200,\n        headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n      });\n    }\n    let vars: Record\u003cstring, any\u003e = { ...(payload || {}) };\n    // Always inject app_url + app_name into template vars for action links\n    vars.app_url = vars.app_url || Deno.env.get(\"APP_BASE_URL\") || \"\";\n    vars.app_name = vars.app_name || Deno.env.get(\"APP_NAME\") || \"Regulator Portal\";\n\n    const { data: cfg } = await admin\n      .from(\"notification_event_configs\")\n      .select(\"*\")\n      .eq(\"event_key\", event_key)\n      .eq(\"is_active\", true)\n      .maybeSingle();\n    if (!cfg) {\n      console.log(\"No active template for\", event_key);\n      return new Response(JSON.stringify({ ok: true, skipped: \"no_template\" }), {\n        status: 200,\n        headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n      });\n    }\n\n    // Channel -\u003e template bindings configured in the Notification Event admin screen.\n    // The published template snapshot wins over the event config's inline templates,\n    // and the resolved (template_id, template_version) is stamped on every audit row\n    // so historical notifications keep the exact wording that was dispatched.\n    type ChannelTemplate = {\n      template_id: string;\n      template_version: number | null;\n      subject: string | null;\n      body: string | null;\n      /** Tokens the template declares as required; drives placeholder integrity. */\n      variables: string[];\n    };\n    const channelTemplates = new Map\u003cstring, ChannelTemplate\u003e();\n    try {\n      const { data: bindings } = await admin\n        .from(\"notification_event_channel_templates\")\n        .select(\"channel, template_id, template_version\")\n        .eq(\"event_config_id\", (cfg as any).id);\n      for (const b of bindings || []) {\n        const version = b.template_version ?? null;\n        let snapshot: any = null;\n        if (version != null) {\n          const { data: v } = await admin\n            .from(\"notification_template_versions\")\n            .select(\"subject, body, version, variables\")\n            .eq(\"template_id\", b.template_id)\n            .eq(\"version\", version)\n            .maybeSingle();\n          snapshot = v;\n        }\n        if (!snapshot) {\n          const { data: v } = await admin\n            .from(\"notification_template_versions\")\n            .select(\"subject, body, version, variables\")\n            .eq(\"template_id\", b.template_id)\n            .order(\"version\", { ascending: false })\n            .limit(1)\n            .maybeSingle();\n          snapshot = v;\n        }\n        if (!snapshot) {\n          const { data: t } = await admin\n            .from(\"notification_templates\")\n            .select(\"subject, body, published_version, status, variables\")\n            .eq(\"id\", b.template_id)\n            .maybeSingle();\n          if (t \u0026\u0026 t.status === \"active\") {\n            snapshot = { subject: t.subject, body: t.body, version: t.published_version, variables: t.variables };\n          }\n        }\n        if (snapshot) {\n          channelTemplates.set(String(b.channel), {\n            template_id: String(b.template_id),\n            template_version: snapshot.version ?? null,\n            subject: snapshot.subject ?? null,\n            body: snapshot.body ?? null,\n            variables: Array.isArray(snapshot.variables) ? snapshot.variables.map(String) : [],\n          });\n        }\n      }\n\n    } catch (bindErr: any) {\n      console.error(\"channel template binding lookup failed\", bindErr?.message || bindErr);\n    }\n\n    const deliveryFrequency = String((cfg as any).delivery_frequency || \"immediate\");\n    const failureEscalation = (cfg as any).failure_escalation \u0026\u0026 typeof (cfg as any).failure_escalation === \"object\"\n      ? (cfg as any).failure_escalation as Record\u003cstring, any\u003e\n      : {};\n\n\n\n    let app: any = null;\n    let ret: any = null;\n    let registration: any = null;\n    if (entity_type === \"application\" \u0026\u0026 entity_id) {\n      app = await loadApplication(admin, entity_id);\n      if (app) {\n        vars.application_number = vars.application_number || app.application_number;\n        vars.applicant_id = vars.applicant_id || app.applicant_id;\n        vars.sector_id = vars.sector_id || app.data?.sector_id;\n        vars.licensee_id = vars.licensee_id || app.data?.licensee_id;\n      }\n    }\n    if (entity_type === \"registration\" \u0026\u0026 entity_id) {\n      registration = await loadRegistration(admin, entity_id);\n      if (registration) {\n        vars.registration_id = vars.registration_id || registration.id;\n        vars.registration_reference = vars.registration_reference || registration.registration_reference;\n        vars.registration_number = vars.registration_number || registration.registration_reference;\n        vars.applicant_id = vars.applicant_id || registration.user_id;\n        vars.applicant_name = vars.applicant_name || registration.applicant_name;\n        vars.applicant_email = vars.applicant_email || registration.email;\n        vars.sector_id = vars.sector_id || registration.sector_id;\n        vars.category_id = vars.category_id || registration.category_id;\n      }\n    }\n    if (entity_type === \"return\" \u0026\u0026 entity_id) {\n      ret = await loadReturn(admin, entity_id);\n      vars = await buildReturnNotificationPayload(admin, {\n        returnId: entity_id,\n        eventKey: String(event_key),\n        payload: vars,\n        actorId: typeof vars.actor_id === \"string\" ? vars.actor_id : null,\n      });\n    }\n\n    // Resolve step/workflow names from any step ids in the payload so templates\n    // using {{step_name}}, {{previous_step_name}}, {{next_step_name}},\n    // {{workflow_name}} render correctly even when callers don't pre-populate them.\n    try {\n      const stepIdsToLoad = new Set\u003cstring\u003e();\n      const currentStepId =\n        (typeof vars.step_id === \"string\" \u0026\u0026 vars.step_id) ||\n        (typeof vars.current_step_id === \"string\" \u0026\u0026 vars.current_step_id) ||\n        (app?.current_step_id ? String(app.current_step_id) : \"\") ||\n        ((ret as any)?.current_step_id ? String((ret as any).current_step_id) : \"\") ||\n        \"\";\n      const nextStepId = typeof vars.new_step_id === \"string\" ? vars.new_step_id : (typeof vars.next_step_id === \"string\" ? vars.next_step_id : \"\");\n      const prevStepId = typeof vars.previous_step_id === \"string\" ? vars.previous_step_id : \"\";\n      if (currentStepId) stepIdsToLoad.add(currentStepId);\n      if (nextStepId) stepIdsToLoad.add(nextStepId);\n      if (prevStepId) stepIdsToLoad.add(prevStepId);\n      if (stepIdsToLoad.size \u003e 0) {\n        const { data: stepRows, error: stepErr } = await admin\n          .from(\"approval_steps\")\n          .select(\"id, name, step_order, workflow_id\")\n          .in(\"id\", Array.from(stepIdsToLoad));\n        if (stepErr) console.error(\"step lookup error:\", stepErr.message);\n        const stepMap = new Map\u003cstring, any\u003e();\n        (stepRows || []).forEach((s: any) =\u003e stepMap.set(String(s.id), s));\n        const workflowIds = Array.from(new Set((stepRows || []).map((s: any) =\u003e s.workflow_id).filter(Boolean))) as string[];\n        const wfMap = new Map\u003cstring, string\u003e();\n        if (workflowIds.length \u003e 0) {\n          const { data: wfRows } = await admin\n            .from(\"approval_workflows\")\n            .select(\"id, name\")\n            .in(\"id\", workflowIds);\n          (wfRows || []).forEach((w: any) =\u003e wfMap.set(String(w.id), String(w.name || \"\")));\n        }\n        const cur = currentStepId ? stepMap.get(currentStepId) : null;\n        if (cur) {\n          vars.step_name = vars.step_name || cur.name || \"\";\n          vars.step_order = vars.step_order ?? cur.step_order ?? \"\";\n          vars.step_level = vars.step_level ?? cur.step_order ?? \"\";\n          if (cur.workflow_id) vars.workflow_name = vars.workflow_name || wfMap.get(String(cur.workflow_id)) || \"\";\n        }\n        const nxt = nextStepId \u0026\u0026 nextStepId !== currentStepId ? stepMap.get(nextStepId) : null;\n        if (nxt) {\n          vars.next_step_name = vars.next_step_name || nxt.name || \"\";\n          vars.next_step_order = vars.next_step_order ?? nxt.step_order ?? \"\";\n        }\n        const prv = prevStepId ? stepMap.get(prevStepId) : null;\n        if (prv) {\n          vars.previous_step_name = vars.previous_step_name || prv.name || \"\";\n          vars.previous_step_order = vars.previous_step_order ?? prv.step_order ?? \"\";\n        }\n      }\n    } catch (stepLookupErr) {\n      console.error(\"step/workflow name lookup failed:\", (stepLookupErr as any)?.message || stepLookupErr);\n    }\n\n    const shouldUseActionOverrides = vars.action_notification_override === true;\n    const overrideStepId = shouldUseActionOverrides \u0026\u0026 typeof vars.step_id === \"string\" ? vars.step_id : null;\n    const overrideActionType = shouldUseActionOverrides \u0026\u0026 typeof vars.action_type === \"string\" ? vars.action_type : null;\n    const explicitOverrideRow = shouldUseActionOverrides ? {\n      event_key: typeof event_key === \"string\" ? event_key : null,\n      recipient_type: typeof vars.recipient_type === \"string\" ? vars.recipient_type : null,\n      recipient_config: (vars.recipient_config \u0026\u0026 typeof vars.recipient_config === \"object\") ? vars.recipient_config as Record\u003cstring, any\u003e : null,\n      template_id: typeof vars.template_id === \"string\" ? vars.template_id : null,\n    } : null;\n    const { eventRows, templateMap } = shouldUseActionOverrides\n      ? await resolveStepActionNotificationOverrides(admin, {\n          stepId: overrideStepId,\n          actionType: overrideActionType,\n          explicitRow: explicitOverrideRow,\n        })\n      : { eventRows: [], templateMap: new Map\u003cstring, { subject: string | null; body: string; channel: string; name: string }\u003e() };\n\n    const dispatchConfigs = shouldUseActionOverrides \u0026\u0026 eventRows.length \u003e 0\n      ? eventRows.map((row) =\u003e ({\n          eventKey: row.event_key,\n          cfg: buildOverrideConfig(cfg as Record\u003cstring, any\u003e, row, templateMap),\n        }))\n      : [{ eventKey: String(event_key), cfg: cfg as Record\u003cstring, any\u003e }];\n\n    for (const dispatchCfg of dispatchConfigs) {\n      const rules: Rule[] = Array.isArray(dispatchCfg.cfg.recipient_rules) ? dispatchCfg.cfg.recipient_rules : [];\n      const recipients = await resolveRecipients(admin, rules, {\n        entity_type,\n        entity_id,\n        payload: vars,\n        app,\n        ret,\n        registration,\n      } as any);\n      summary.recipients += recipients.length;\n      console.log(\"dispatch-notification-event\", { event_key: dispatchCfg.eventKey, entity_type, entity_id, recipient_count: recipients.length });\n\n      const channels: string[] = Array.isArray(dispatchCfg.cfg.channels) \u0026\u0026 dispatchCfg.cfg.channels.length ? dispatchCfg.cfg.channels : [\"in_app\"];\n\n      // Audit invariant: an event that resolves nobody must leave a visible,\n      // explicit no-recipient record instead of silently producing nothing.\n      if (recipients.length === 0) {\n        summary.skipped++;\n        await admin.from(\"notification_dispatch_log\").insert({\n          event_key: dispatchCfg.eventKey,\n          entity_type: entity_type || null,\n          entity_id: entity_id || null,\n          recipient_user_id: null,\n          channel: channels[0] || \"in_app\",\n          dedupe_key: [dispatchCfg.eventKey, entity_type || \"-\", entity_id || \"-\", \"no-recipient\", Date.now()].join(\"|\"),\n          status: \"skipped\",\n          queued_at: new Date().toISOString(),\n          provider: (channels[0] || \"in_app\") === \"email\" ? \"smtp\" : \"in_app\",\n          error: \"no_recipient_resolved\",\n          error_details: { reason: \"no_recipient_resolved\", rules },\n        });\n        continue;\n      }\n\n      const dedupeWindow = Math.max(0, Number(dispatchCfg.cfg.dedupe_window_seconds) || 60);\n      const dedupeBucket = reminder_window\n        ? `rw:${reminder_window}`\n        : String(Math.floor(Date.now() / 1000 / Math.max(dedupeWindow, 1)));\n\n      const inAppTpl = channelTemplates.get(\"in_app\");\n      const emailTpl = channelTemplates.get(\"email\");\n      const smsTpl = channelTemplates.get(\"sms\");\n      const title = stripUnresolvedTemplateTokens(\n        render(inAppTpl?.subject || dispatchCfg.cfg.title_template, vars) || String(dispatchCfg.eventKey),\n      );\n      const message = stripUnresolvedTemplateTokens(\n        render(inAppTpl?.body || dispatchCfg.cfg.message_template, vars) || \"\",\n      );\n      // Reviewer-supplied subject/body overrides take precedence when the\n      // workflow action was confirmed through the Email Preview dialog.\n      const subjectOverride = typeof vars.subject_override === \"string\" \u0026\u0026 vars.subject_override.length \u003e 0\n        ? stripUnresolvedTemplateTokens(render(vars.subject_override, vars))\n        : null;\n      const bodyOverride = typeof vars.body_override === \"string\" \u0026\u0026 vars.body_override.length \u003e 0\n        ? stripUnresolvedTemplateTokens(render(vars.body_override, vars))\n        : null;\n      const emailSubject = subjectOverride\n        ?? stripUnresolvedTemplateTokens(render(emailTpl?.subject || dispatchCfg.cfg.email_subject_template, vars) || title);\n      const emailBody = bodyOverride\n        ?? stripUnresolvedTemplateTokens(render(emailTpl?.body || dispatchCfg.cfg.email_body_template, vars) || message);\n      const templateForChannel = (channel: string): ChannelTemplate | undefined =\u003e\n        channel === \"email\" ? emailTpl : channel === \"sms\" ? smsTpl : inAppTpl;\n      const templateIdFor = (channel: string): string | null =\u003e\n        templateForChannel(channel)?.template_id\n        ?? (typeof dispatchCfg.cfg.template_id === \"string\" ? dispatchCfg.cfg.template_id : null);\n      const templateVersionFor = (channel: string): number | null =\u003e\n        templateForChannel(channel)?.template_version ?? null;\n      // FRD: every audit row must state whether a published template was used or\n      // whether the built-in emergency wording had to be substituted.\n      const usedFallbackFor = (channel: string): boolean =\u003e !templateForChannel(channel);\n      const emailBranding = await loadEmailBranding(admin);\n      const emailHtml = renderBrandedEmail({\n        appName: String(vars.app_name || emailBranding.appName),\n        logoUrl: emailBranding.logoUrl,\n        tagline: emailBranding.tagline,\n        brandColor: emailBranding.brandColor,\n        heading: emailSubject,\n        paragraphs: emailBody ? emailBody.split(/\\n{2,}/) : [],\n        details: detailsFromVars(vars as Record\u003cstring, unknown\u003e),\n        ctaUrl: typeof vars.cta_url === \"string\" ? vars.cta_url : \"\",\n        ctaLabel: typeof vars.cta_label === \"string\" ? vars.cta_label : \"Open Portal\",\n        supportEmail: typeof vars.support_email === \"string\" \u0026\u0026 vars.support_email ? vars.support_email : emailBranding.supportEmail,\n        supportPhone: emailBranding.supportPhone,\n        footerText: emailBranding.footerText || undefined,\n      });\n\n      const severity = classifySeverity(event_key, dispatchCfg.cfg.notification_type);\n      const category = classifyCategory(event_key, dispatchCfg.cfg.notification_type);\n      const module = classifyModule(event_key, entity_type);\n      const sourceReference = [vars.application_number, vars.registration_reference, vars.unique_id, vars.reference, vars.complaint_reference]\n        .find((v) =\u003e typeof v === \"string\" \u0026\u0026 v.length \u003e 0) as string | undefined;\n      const sourceRoute = await resolveSourceRoute(admin, entity_type, entity_id);\n      // Placeholder integrity: a published template that references a token the\n      // payload does not carry must fail loudly (retryable) rather than silently\n      // rendering an incomplete regulatory message.\n      const missingTokensFor = (channel: string): string[] =\u003e {\n        const tpl = channel === \"email\" ? emailTpl : channel === \"sms\" ? smsTpl : inAppTpl;\n        if (!tpl || tpl.variables.length === 0) return [];\n        const missing = new Set([\n          ...unresolvedTokens(tpl.subject, vars),\n          ...unresolvedTokens(tpl.body, vars),\n        ]);\n        // Only tokens the template declares are treated as required; system tokens\n        // (cta_url, support_email, …) stay optional and are stripped as before.\n        // DEF-E3-08: a token the template uses only inside its own\n        // {{#token}}…{{/token}} section is optional by the template's design.\n        const text = `${tpl.subject || \"\"}\\n${tpl.body || \"\"}`;\n        return [...missing].filter((t) =\u003e tpl.variables.includes(t) \u0026\u0026 !tokenOnlyInOwnSection(text, t));\n      };\n\n\n\n      // E4-B1: three-state origin (genuine / qa / unknown). Anything but genuine holds external email.\n      const originDecision = await resolveEmailOrigin(admin, { entityType: entity_type, entityId: entity_id, payload });\n      const qaOrigin = originDecision.origin !== \"genuine\";\n      const originCode = originHoldCode(originDecision) || \"qa_suppressed\";\n      const originDetails = { reason: originDecision.origin === \"qa\" ? \"qa_origin_email_suppressed\" : originDecision.reason, origin: originDecision.origin };\n      // S14 (DEF-E4-13): an event of QA origin is shown in-app only to QA identities, so\n      // certification activity never appears in a genuine administrator's notices.\n      // Genuine events are untouched; this only ever withholds.\n      let qaRecipientIds: Set\u003cstring\u003e | null = null;\n      if (originDecision.origin === \"qa\") {\n        const ids = recipients.filter((r) =\u003e !r.startsWith(\"email:\"));\n        const { data: reg } = ids.length ? await admin.from(\"qa_identity_registry\").select(\"user_id\").in(\"user_id\", ids) : { data: [] as any[] };\n        qaRecipientIds = new Set((reg || []).map((r: any) =\u003e String(r.user_id)));\n      }\n      for (const userId of recipients) {\n        if (qaRecipientIds \u0026\u0026 !userId.startsWith(\"email:\") \u0026\u0026 !qaRecipientIds.has(userId)) {\n          summary.skipped++;\n          await admin.from(\"notification_dispatch_log\").insert({\n            event_key: dispatchCfg.eventKey, entity_type: entity_type || null, entity_id: entity_id || null,\n            recipient_user_id: userId, channel: \"in_app\", status: \"skipped\",\n            dedupe_key: [event_key, entity_type || \"-\", entity_id || \"-\", userId, \"qa_hold\", dedupeBucket].join(\"|\"),\n            error: \"qa_origin_recipient_withheld\", error_details: { reason: \"qa_origin_non_qa_recipient\" },\n          });\n          continue;\n        }\n        const isDirectEmail = userId.startsWith(\"email:\");\n        const pref = isDirectEmail ? null : await effectivePreference(admin, userId, dispatchCfg.eventKey);\n        for (const channel of channels) {\n        const dedupeKey = [event_key, entity_type || \"-\", entity_id || \"-\", userId, channel, dedupeBucket].join(\"|\");\n        const { data: insertedRow, error: dedupeErr } = await admin\n          .from(\"notification_dispatch_log\")\n          .insert({\n            event_key: dispatchCfg.eventKey,\n            entity_type: entity_type || null,\n            entity_id: entity_id || null,\n            recipient_user_id: isDirectEmail ? null : userId,\n            channel,\n            dedupe_key: dedupeKey,\n            status: \"queued\",\n            queued_at: new Date().toISOString(),\n            provider: channel === \"email\" ? \"smtp\" : \"in_app\",\n            reminder_window: reminder_window || null,\n            subject: channel === \"email\" ? emailSubject : title,\n            rendered_content: channel === \"email\" ? emailBody : message,\n            template_id: templateIdFor(channel),\n            template_version: templateVersionFor(channel),\n            used_fallback_template: usedFallbackFor(channel),\n            payload: {\n              vars,\n              event_key: dispatchCfg.eventKey,\n              entity_type,\n              entity_id,\n              delivery_frequency: deliveryFrequency,\n              failure_escalation: failureEscalation,\n            },\n          })\n          .select(\"id\")\n          .maybeSingle();\n        if (dedupeErr) {\n          summary.skipped++;\n          continue;\n        }\n        const logId = insertedRow?.id;\n\n        // Placeholder integrity gate: fail safe and retryable, naming the tokens.\n        const missingTokens = missingTokensFor(channel);\n        // E3-N7: trusted QA origin is decided BEFORE template validation for\n        // external email, so a template defect can never leave a QA email row\n        // \"failed / retrying\". In-app handling is unchanged.\n        const gate = emailGateDecision(channel, qaOrigin, missingTokens);\n        if (gate === \"qa_suppressed\") {\n          summary.skipped++;\n          await admin\n            .from(\"notification_dispatch_log\")\n            .update({ status: \"skipped\", error: originCode, error_details: originDetails, last_attempt_at: new Date().toISOString() })\n            .eq(\"id\", logId);\n          continue;\n        }\n        if (gate === \"template_failure\") {\n          summary.skipped++;\n          console.error(\"unresolved_required_placeholder\", dispatchCfg.eventKey, channel, missingTokens);\n          await admin\n            .from(\"notification_dispatch_log\")\n            .update({\n              status: \"failed\",\n              error: `unresolved_required_placeholder: ${missingTokens.join(\",\")}`,\n              error_details: {\n                reason: \"unresolved_required_placeholder\",\n                channel,\n                missing_tokens: missingTokens,\n              },\n              attempts: 1,\n              retry_count: 0,\n              failed_at: new Date().toISOString(),\n              last_attempt_at: new Date().toISOString(),\n              next_attempt_at: new Date(Date.now() + 15 * 60_000).toISOString(),\n            })\n            .eq(\"id\", logId);\n          continue;\n        }\n\n        // Preference gate — mandatory notifications are already forced on by the resolver.\n\n        if (!channelAllowed(pref, channel)) {\n          summary.skipped++;\n          await admin\n            .from(\"notification_dispatch_log\")\n            .update({\n              status: \"skipped\",\n              error: \"recipient_preference_opted_out\",\n              error_details: { reason: \"recipient_preference_opted_out\", channel, preference: pref },\n              last_attempt_at: new Date().toISOString(),\n            })\n            .eq(\"id\", logId);\n          continue;\n        }\n\n        // Delivery frequency rule from the event configuration. Non-immediate\n        // frequencies hand the email off to the hourly/daily digest worker; the\n        // in-app record is still written so the inbox stays current. Critical and\n        // high severity events are always immediate (regulatory requirement).\n        if (\n          channel === \"email\"\n          \u0026\u0026 deliveryFrequency !== \"immediate\"\n          \u0026\u0026 severity !== \"critical\"\n          \u0026\u0026 severity !== \"high\"\n        ) {\n          summary.skipped++;\n          await admin\n            .from(\"notification_dispatch_log\")\n            .update({\n              status: \"skipped\",\n              error: \"deferred_to_digest\",\n              error_details: { reason: \"deferred_to_digest\", frequency: deliveryFrequency, channel },\n              last_attempt_at: new Date().toISOString(),\n            })\n            .eq(\"id\", logId);\n          continue;\n        }\n\n\n        try {\n          if (channel === \"in_app\") {\n            if (isDirectEmail) {\n              summary.skipped++;\n              await admin\n                .from(\"notification_dispatch_log\")\n                .update({ status: \"skipped\", error: \"direct_email_in_app_unsupported\", last_attempt_at: new Date().toISOString() })\n                .eq(\"id\", logId);\n              continue;\n            }\n            const { data: createdRow, error } = await admin.from(\"notifications\").insert({\n              user_id: userId,\n              title,\n              message,\n              preview: buildPreview(message),\n              type: dispatchCfg.cfg.notification_type || \"info\",\n              entity_type: entity_type || null,\n              entity_id: entity_id || null,\n              source_reference: sourceReference || null,\n              source_route: sourceRoute,\n              channel: \"in_app\",\n              status: \"unread\",\n              delivery_status: \"delivered\",\n              event_key,\n              dedupe_key: `${dedupeKey}|inapp`,\n              severity,\n              category,\n              module,\n              system_required: pref?.system_required === true,\n              action_required: category === \"action_required\",\n              template_id: templateIdFor(\"in_app\"),\n              template_version: templateVersionFor(\"in_app\"),\n              metadata: { event_key: dispatchCfg.eventKey, reminder_window: reminder_window || null },\n            }).select(\"id\").maybeSingle();\n            if (error) throw error;\n            await admin\n              .from(\"notification_dispatch_log\")\n              .update({\n                status: \"delivered\",\n                notification_id: createdRow?.id || null,\n                sent_at: new Date().toISOString(),\n                delivered_at: new Date().toISOString(),\n                last_attempt_at: new Date().toISOString(),\n              })\n              .eq(\"id\", logId);\n            if (createdRow?.id) {\n              await admin.rpc(\"log_notification_audit\", {\n                _action: \"NOTIFICATION_CREATED\",\n                _notification_ids: [createdRow.id],\n                _metadata: { event_key: dispatchCfg.eventKey, channel: \"in_app\", severity, category },\n              });\n            }\n            summary.sent++;\n          } else if (channel === \"email\") {\n            if (qaOrigin) {\n              summary.skipped++;\n              await admin\n                .from(\"notification_dispatch_log\")\n                .update({ status: \"skipped\", error: originCode, error_details: originDetails, last_attempt_at: new Date().toISOString() })\n                .eq(\"id\", logId);\n              continue;\n            }\n            const email = isDirectEmail\n              ? userId.slice(\"email:\".length)\n              : await resolveRecipientEmail(admin, userId);\n            if (!email) {\n              summary.skipped++;\n              await admin\n                .from(\"notification_dispatch_log\")\n                .update({ status: \"skipped\", error: \"no_email\", error_details: { reason: \"no_email\" }, last_attempt_at: new Date().toISOString() })\n                .eq(\"id\", logId);\n              continue;\n            }\n            await admin\n              .from(\"notification_dispatch_log\")\n              .update({ recipient_email: email, status: \"processing\" })\n              .eq(\"id\", logId);\n            // send-notification updates the log row (sent_at / error / retry_count) when dispatch_log_id is supplied.\n            try {\n              await admin.functions.invoke(\"send-notification\", {\n                body: {\n                  type: \"email\",\n                  to: email,\n                  subject: emailSubject,\n                  body: emailBody,\n                  html: emailHtml,\n                  dispatch_log_id: logId,\n                },\n              });\n            } catch (e: any) {\n              console.error(\"send-notification email failed\", e?.message || e);\n              await admin\n                .from(\"notification_dispatch_log\")\n                .update({\n                  status: \"failed\",\n                  error: String(e?.message || e).slice(0, 500),\n                  error_details: { message: String(e?.message || e).slice(0, 500), channel: \"email\" },\n                  failed_at: new Date().toISOString(),\n                  last_attempt_at: new Date().toISOString(),\n                })\n                .eq(\"id\", logId);\n              summary.failed++;\n              continue;\n            }\n            // Mirror to in-app inbox so users see the email even if SMTP fails silently\n            const { data: emailRow } = await admin.from(\"notifications\").insert({\n              user_id: isDirectEmail ? null : userId,\n              title: emailSubject,\n              message: emailBody,\n              preview: buildPreview(emailBody),\n              type: dispatchCfg.cfg.notification_type || \"info\",\n              entity_type: entity_type || null,\n              entity_id: entity_id || null,\n              source_reference: sourceReference || null,\n              source_route: sourceRoute,\n              channel: \"email\",\n              status: \"unread\",\n              delivery_status: \"queued\",\n              event_key,\n              dedupe_key: `${dedupeKey}|email`,\n              severity,\n              category,\n              module,\n              system_required: pref?.system_required === true,\n              template_id: templateIdFor(\"email\"),\n              template_version: templateVersionFor(\"email\"),\n              metadata: { event_key: dispatchCfg.eventKey, recipient_email: email },\n            }).select(\"id\").maybeSingle();\n            if (emailRow?.id) {\n              await admin.from(\"notification_dispatch_log\").update({ notification_id: emailRow.id }).eq(\"id\", logId);\n              await admin.rpc(\"log_notification_audit\", {\n                _action: \"NOTIFICATION_CREATED\",\n                _notification_ids: [emailRow.id],\n                _metadata: { event_key: dispatchCfg.eventKey, channel: \"email\", severity, category },\n              });\n            }\n            summary.sent++;\n          } else if (channel === \"sms\") {\n            // No SMS provider is configured for this deployment. Record the\n            // attempt honestly as skipped rather than leaving a queued row that\n            // would look like a pending or successful send.\n            summary.skipped++;\n            await admin\n              .from(\"notification_dispatch_log\")\n              .update({\n                status: \"skipped\",\n                provider: \"none\",\n                error: SMS_UNAVAILABLE_REASON,\n                error_details: { reason: SMS_UNAVAILABLE_REASON, channel: \"sms\" },\n                last_attempt_at: new Date().toISOString(),\n              })\n              .eq(\"id\", logId);\n            continue;\n          } else {\n            summary.skipped++;\n            await admin\n              .from(\"notification_dispatch_log\")\n              .update({\n                status: \"skipped\",\n                error: \"unsupported_channel\",\n                error_details: { reason: \"unsupported_channel\", channel },\n                last_attempt_at: new Date().toISOString(),\n              })\n              .eq(\"id\", logId);\n            continue;\n          }\n\n        } catch (e: any) {\n          console.error(\"dispatch failure\", event_key, userId, channel, e?.message || e);\n          await admin\n            .from(\"notification_dispatch_log\")\n            .update({ status: \"failed\", error: String(e?.message || e).slice(0, 500), last_attempt_at: new Date().toISOString() })\n            .eq(\"id\", logId);\n          summary.failed++;\n        }\n      }\n      }\n    }\n\n    return new Response(JSON.stringify({ ok: true, event_key, ...summary }), {\n      status: 200,\n      headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n    });\n  } catch (e: any) {\n    console.error(\"dispatch-notification-event fatal\", e?.message || e);\n    return new Response(JSON.stringify({ ok: false, error: String(e?.message || e), ...summary }), {\n      status: 200,\n      headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n    });\n  }\n})"
                    },
                    "startColumn": 1,
                    "startLine": 1021
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Others can send messages or use service credits through your app",
          "control_id": "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1",
          "control_ids": [
            "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1"
          ],
          "control_threat": "A caller can send messages in the owner's name, use credits or incur usage charges on the owner's connected service accounts, or make the app send requests to destinations the caller chooses.\n",
          "control_title": "Outbound effects stay within what the requester may do",
          "finding_family_key": "supabase/functions/dispatch-notification-event/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/dispatch-notification-event/index.ts"
                },
                "region": {
                  "endColumn": 3,
                  "endLine": 1711,
                  "snippet": {
                    "text": "Deno.serve(async (req) =\u003e {\n  if (req.method === \"OPTIONS\") return new Response(\"ok\", { headers: corsHeaders });\n\n  // Accept either a worker/cron invocation (service key or worker token) OR a\n  // signed-in user session — the client fires business events (submissions,\n  // payments, screening, appeals) through this dispatcher with its user JWT.\n  const __workerGate = requireWorkerInvocation(req);\n  if (!__workerGate.ok) {\n    const authHeader = req.headers.get(\"Authorization\") || \"\";\n    let authorizedUser = false;\n    if (authHeader.startsWith(\"Bearer \")) {\n      try {\n        const userClient = createClient(\n          Deno.env.get(\"SUPABASE_URL\")!,\n          Deno.env.get(\"SUPABASE_ANON_KEY\") ?? Deno.env.get(\"SUPABASE_PUBLISHABLE_KEY\") ?? \"\",\n          { global: { headers: { Authorization: authHeader } } },\n        );\n        const token = authHeader.replace(/^Bearer\\s+/i, \"\").trim();\n        const { data, error } = await userClient.auth.getClaims(token);\n        authorizedUser = !error \u0026\u0026 !!data?.claims?.sub;\n      } catch {\n        authorizedUser = false;\n      }\n    }\n    if (!authorizedUser) return __workerGate.response;\n  }\n\n  const summary: Record\u003cstring, any\u003e = { sent: 0, skipped: 0, failed: 0, recipients: 0 };\n  try {\n    const supabaseUrl = Deno.env.get(\"SUPABASE_URL\")!;\n    const serviceKey = Deno.env.get(\"SUPABASE_SERVICE_ROLE_KEY\")!;\n    const admin = createClient(supabaseUrl, serviceKey);\n\n    // `reminder_window` (e.g. \"30d\", \"15d\", \"1d\", \"0d\") makes dedupe per-window for cron-driven reminders.\n    const { event_key, entity_type, entity_id, payload, reminder_window } = await req.json();\n    if (!event_key) {\n      return new Response(JSON.stringify({ error: \"event_key required\" }), {\n        status: 200,\n        headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n      });\n    }\n    let vars: Record\u003cstring, any\u003e = { ...(payload || {}) };\n    // Always inject app_url + app_name into template vars for action links\n    vars.app_url = vars.app_url || Deno.env.get(\"APP_BASE_URL\") || \"\";\n    vars.app_name = vars.app_name || Deno.env.get(\"APP_NAME\") || \"Regulator Portal\";\n\n    const { data: cfg } = await admin\n      .from(\"notification_event_configs\")\n      .select(\"*\")\n      .eq(\"event_key\", event_key)\n      .eq(\"is_active\", true)\n      .maybeSingle();\n    if (!cfg) {\n      console.log(\"No active template for\", event_key);\n      return new Response(JSON.stringify({ ok: true, skipped: \"no_template\" }), {\n        status: 200,\n        headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n      });\n    }\n\n    // Channel -\u003e template bindings configured in the Notification Event admin screen.\n    // The published template snapshot wins over the event config's inline templates,\n    // and the resolved (template_id, template_version) is stamped on every audit row\n    // so historical notifications keep the exact wording that was dispatched.\n    type ChannelTemplate = {\n      template_id: string;\n      template_version: number | null;\n      subject: string | null;\n      body: string | null;\n      /** Tokens the template declares as required; drives placeholder integrity. */\n      variables: string[];\n    };\n    const channelTemplates = new Map\u003cstring, ChannelTemplate\u003e();\n    try {\n      const { data: bindings } = await admin\n        .from(\"notification_event_channel_templates\")\n        .select(\"channel, template_id, template_version\")\n        .eq(\"event_config_id\", (cfg as any).id);\n      for (const b of bindings || []) {\n        const version = b.template_version ?? null;\n        let snapshot: any = null;\n        if (version != null) {\n          const { data: v } = await admin\n            .from(\"notification_template_versions\")\n            .select(\"subject, body, version, variables\")\n            .eq(\"template_id\", b.template_id)\n            .eq(\"version\", version)\n            .maybeSingle();\n          snapshot = v;\n        }\n        if (!snapshot) {\n          const { data: v } = await admin\n            .from(\"notification_template_versions\")\n            .select(\"subject, body, version, variables\")\n            .eq(\"template_id\", b.template_id)\n            .order(\"version\", { ascending: false })\n            .limit(1)\n            .maybeSingle();\n          snapshot = v;\n        }\n        if (!snapshot) {\n          const { data: t } = await admin\n            .from(\"notification_templates\")\n            .select(\"subject, body, published_version, status, variables\")\n            .eq(\"id\", b.template_id)\n            .maybeSingle();\n          if (t \u0026\u0026 t.status === \"active\") {\n            snapshot = { subject: t.subject, body: t.body, version: t.published_version, variables: t.variables };\n          }\n        }\n        if (snapshot) {\n          channelTemplates.set(String(b.channel), {\n            template_id: String(b.template_id),\n            template_version: snapshot.version ?? null,\n            subject: snapshot.subject ?? null,\n            body: snapshot.body ?? null,\n            variables: Array.isArray(snapshot.variables) ? snapshot.variables.map(String) : [],\n          });\n        }\n      }\n\n    } catch (bindErr: any) {\n      console.error(\"channel template binding lookup failed\", bindErr?.message || bindErr);\n    }\n\n    const deliveryFrequency = String((cfg as any).delivery_frequency || \"immediate\");\n    const failureEscalation = (cfg as any).failure_escalation \u0026\u0026 typeof (cfg as any).failure_escalation === \"object\"\n      ? (cfg as any).failure_escalation as Record\u003cstring, any\u003e\n      : {};\n\n\n\n    let app: any = null;\n    let ret: any = null;\n    let registration: any = null;\n    if (entity_type === \"application\" \u0026\u0026 entity_id) {\n      app = await loadApplication(admin, entity_id);\n      if (app) {\n        vars.application_number = vars.application_number || app.application_number;\n        vars.applicant_id = vars.applicant_id || app.applicant_id;\n        vars.sector_id = vars.sector_id || app.data?.sector_id;\n        vars.licensee_id = vars.licensee_id || app.data?.licensee_id;\n      }\n    }\n    if (entity_type === \"registration\" \u0026\u0026 entity_id) {\n      registration = await loadRegistration(admin, entity_id);\n      if (registration) {\n        vars.registration_id = vars.registration_id || registration.id;\n        vars.registration_reference = vars.registration_reference || registration.registration_reference;\n        vars.registration_number = vars.registration_number || registration.registration_reference;\n        vars.applicant_id = vars.applicant_id || registration.user_id;\n        vars.applicant_name = vars.applicant_name || registration.applicant_name;\n        vars.applicant_email = vars.applicant_email || registration.email;\n        vars.sector_id = vars.sector_id || registration.sector_id;\n        vars.category_id = vars.category_id || registration.category_id;\n      }\n    }\n    if (entity_type === \"return\" \u0026\u0026 entity_id) {\n      ret = await loadReturn(admin, entity_id);\n      vars = await buildReturnNotificationPayload(admin, {\n        returnId: entity_id,\n        eventKey: String(event_key),\n        payload: vars,\n        actorId: typeof vars.actor_id === \"string\" ? vars.actor_id : null,\n      });\n    }\n\n    // Resolve step/workflow names from any step ids in the payload so templates\n    // using {{step_name}}, {{previous_step_name}}, {{next_step_name}},\n    // {{workflow_name}} render correctly even when callers don't pre-populate them.\n    try {\n      const stepIdsToLoad = new Set\u003cstring\u003e();\n      const currentStepId =\n        (typeof vars.step_id === \"string\" \u0026\u0026 vars.step_id) ||\n        (typeof vars.current_step_id === \"string\" \u0026\u0026 vars.current_step_id) ||\n        (app?.current_step_id ? String(app.current_step_id) : \"\") ||\n        ((ret as any)?.current_step_id ? String((ret as any).current_step_id) : \"\") ||\n        \"\";\n      const nextStepId = typeof vars.new_step_id === \"string\" ? vars.new_step_id : (typeof vars.next_step_id === \"string\" ? vars.next_step_id : \"\");\n      const prevStepId = typeof vars.previous_step_id === \"string\" ? vars.previous_step_id : \"\";\n      if (currentStepId) stepIdsToLoad.add(currentStepId);\n      if (nextStepId) stepIdsToLoad.add(nextStepId);\n      if (prevStepId) stepIdsToLoad.add(prevStepId);\n      if (stepIdsToLoad.size \u003e 0) {\n        const { data: stepRows, error: stepErr } = await admin\n          .from(\"approval_steps\")\n          .select(\"id, name, step_order, workflow_id\")\n          .in(\"id\", Array.from(stepIdsToLoad));\n        if (stepErr) console.error(\"step lookup error:\", stepErr.message);\n        const stepMap = new Map\u003cstring, any\u003e();\n        (stepRows || []).forEach((s: any) =\u003e stepMap.set(String(s.id), s));\n        const workflowIds = Array.from(new Set((stepRows || []).map((s: any) =\u003e s.workflow_id).filter(Boolean))) as string[];\n        const wfMap = new Map\u003cstring, string\u003e();\n        if (workflowIds.length \u003e 0) {\n          const { data: wfRows } = await admin\n            .from(\"approval_workflows\")\n            .select(\"id, name\")\n            .in(\"id\", workflowIds);\n          (wfRows || []).forEach((w: any) =\u003e wfMap.set(String(w.id), String(w.name || \"\")));\n        }\n        const cur = currentStepId ? stepMap.get(currentStepId) : null;\n        if (cur) {\n          vars.step_name = vars.step_name || cur.name || \"\";\n          vars.step_order = vars.step_order ?? cur.step_order ?? \"\";\n          vars.step_level = vars.step_level ?? cur.step_order ?? \"\";\n          if (cur.workflow_id) vars.workflow_name = vars.workflow_name || wfMap.get(String(cur.workflow_id)) || \"\";\n        }\n        const nxt = nextStepId \u0026\u0026 nextStepId !== currentStepId ? stepMap.get(nextStepId) : null;\n        if (nxt) {\n          vars.next_step_name = vars.next_step_name || nxt.name || \"\";\n          vars.next_step_order = vars.next_step_order ?? nxt.step_order ?? \"\";\n        }\n        const prv = prevStepId ? stepMap.get(prevStepId) : null;\n        if (prv) {\n          vars.previous_step_name = vars.previous_step_name || prv.name || \"\";\n          vars.previous_step_order = vars.previous_step_order ?? prv.step_order ?? \"\";\n        }\n      }\n    } catch (stepLookupErr) {\n      console.error(\"step/workflow name lookup failed:\", (stepLookupErr as any)?.message || stepLookupErr);\n    }\n\n    const shouldUseActionOverrides = vars.action_notification_override === true;\n    const overrideStepId = shouldUseActionOverrides \u0026\u0026 typeof vars.step_id === \"string\" ? vars.step_id : null;\n    const overrideActionType = shouldUseActionOverrides \u0026\u0026 typeof vars.action_type === \"string\" ? vars.action_type : null;\n    const explicitOverrideRow = shouldUseActionOverrides ? {\n      event_key: typeof event_key === \"string\" ? event_key : null,\n      recipient_type: typeof vars.recipient_type === \"string\" ? vars.recipient_type : null,\n      recipient_config: (vars.recipient_config \u0026\u0026 typeof vars.recipient_config === \"object\") ? vars.recipient_config as Record\u003cstring, any\u003e : null,\n      template_id: typeof vars.template_id === \"string\" ? vars.template_id : null,\n    } : null;\n    const { eventRows, templateMap } = shouldUseActionOverrides\n      ? await resolveStepActionNotificationOverrides(admin, {\n          stepId: overrideStepId,\n          actionType: overrideActionType,\n          explicitRow: explicitOverrideRow,\n        })\n      : { eventRows: [], templateMap: new Map\u003cstring, { subject: string | null; body: string; channel: string; name: string }\u003e() };\n\n    const dispatchConfigs = shouldUseActionOverrides \u0026\u0026 eventRows.length \u003e 0\n      ? eventRows.map((row) =\u003e ({\n          eventKey: row.event_key,\n          cfg: buildOverrideConfig(cfg as Record\u003cstring, any\u003e, row, templateMap),\n        }))\n      : [{ eventKey: String(event_key), cfg: cfg as Record\u003cstring, any\u003e }];\n\n    for (const dispatchCfg of dispatchConfigs) {\n      const rules: Rule[] = Array.isArray(dispatchCfg.cfg.recipient_rules) ? dispatchCfg.cfg.recipient_rules : [];\n      const recipients = await resolveRecipients(admin, rules, {\n        entity_type,\n        entity_id,\n        payload: vars,\n        app,\n        ret,\n        registration,\n      } as any);\n      summary.recipients += recipients.length;\n      console.log(\"dispatch-notification-event\", { event_key: dispatchCfg.eventKey, entity_type, entity_id, recipient_count: recipients.length });\n\n      const channels: string[] = Array.isArray(dispatchCfg.cfg.channels) \u0026\u0026 dispatchCfg.cfg.channels.length ? dispatchCfg.cfg.channels : [\"in_app\"];\n\n      // Audit invariant: an event that resolves nobody must leave a visible,\n      // explicit no-recipient record instead of silently producing nothing.\n      if (recipients.length === 0) {\n        summary.skipped++;\n        await admin.from(\"notification_dispatch_log\").insert({\n          event_key: dispatchCfg.eventKey,\n          entity_type: entity_type || null,\n          entity_id: entity_id || null,\n          recipient_user_id: null,\n          channel: channels[0] || \"in_app\",\n          dedupe_key: [dispatchCfg.eventKey, entity_type || \"-\", entity_id || \"-\", \"no-recipient\", Date.now()].join(\"|\"),\n          status: \"skipped\",\n          queued_at: new Date().toISOString(),\n          provider: (channels[0] || \"in_app\") === \"email\" ? \"smtp\" : \"in_app\",\n          error: \"no_recipient_resolved\",\n          error_details: { reason: \"no_recipient_resolved\", rules },\n        });\n        continue;\n      }\n\n      const dedupeWindow = Math.max(0, Number(dispatchCfg.cfg.dedupe_window_seconds) || 60);\n      const dedupeBucket = reminder_window\n        ? `rw:${reminder_window}`\n        : String(Math.floor(Date.now() / 1000 / Math.max(dedupeWindow, 1)));\n\n      const inAppTpl = channelTemplates.get(\"in_app\");\n      const emailTpl = channelTemplates.get(\"email\");\n      const smsTpl = channelTemplates.get(\"sms\");\n      const title = stripUnresolvedTemplateTokens(\n        render(inAppTpl?.subject || dispatchCfg.cfg.title_template, vars) || String(dispatchCfg.eventKey),\n      );\n      const message = stripUnresolvedTemplateTokens(\n        render(inAppTpl?.body || dispatchCfg.cfg.message_template, vars) || \"\",\n      );\n      // Reviewer-supplied subject/body overrides take precedence when the\n      // workflow action was confirmed through the Email Preview dialog.\n      const subjectOverride = typeof vars.subject_override === \"string\" \u0026\u0026 vars.subject_override.length \u003e 0\n        ? stripUnresolvedTemplateTokens(render(vars.subject_override, vars))\n        : null;\n      const bodyOverride = typeof vars.body_override === \"string\" \u0026\u0026 vars.body_override.length \u003e 0\n        ? stripUnresolvedTemplateTokens(render(vars.body_override, vars))\n        : null;\n      const emailSubject = subjectOverride\n        ?? stripUnresolvedTemplateTokens(render(emailTpl?.subject || dispatchCfg.cfg.email_subject_template, vars) || title);\n      const emailBody = bodyOverride\n        ?? stripUnresolvedTemplateTokens(render(emailTpl?.body || dispatchCfg.cfg.email_body_template, vars) || message);\n      const templateForChannel = (channel: string): ChannelTemplate | undefined =\u003e\n        channel === \"email\" ? emailTpl : channel === \"sms\" ? smsTpl : inAppTpl;\n      const templateIdFor = (channel: string): string | null =\u003e\n        templateForChannel(channel)?.template_id\n        ?? (typeof dispatchCfg.cfg.template_id === \"string\" ? dispatchCfg.cfg.template_id : null);\n      const templateVersionFor = (channel: string): number | null =\u003e\n        templateForChannel(channel)?.template_version ?? null;\n      // FRD: every audit row must state whether a published template was used or\n      // whether the built-in emergency wording had to be substituted.\n      const usedFallbackFor = (channel: string): boolean =\u003e !templateForChannel(channel);\n      const emailBranding = await loadEmailBranding(admin);\n      const emailHtml = renderBrandedEmail({\n        appName: String(vars.app_name || emailBranding.appName),\n        logoUrl: emailBranding.logoUrl,\n        tagline: emailBranding.tagline,\n        brandColor: emailBranding.brandColor,\n        heading: emailSubject,\n        paragraphs: emailBody ? emailBody.split(/\\n{2,}/) : [],\n        details: detailsFromVars(vars as Record\u003cstring, unknown\u003e),\n        ctaUrl: typeof vars.cta_url === \"string\" ? vars.cta_url : \"\",\n        ctaLabel: typeof vars.cta_label === \"string\" ? vars.cta_label : \"Open Portal\",\n        supportEmail: typeof vars.support_email === \"string\" \u0026\u0026 vars.support_email ? vars.support_email : emailBranding.supportEmail,\n        supportPhone: emailBranding.supportPhone,\n        footerText: emailBranding.footerText || undefined,\n      });\n\n      const severity = classifySeverity(event_key, dispatchCfg.cfg.notification_type);\n      const category = classifyCategory(event_key, dispatchCfg.cfg.notification_type);\n      const module = classifyModule(event_key, entity_type);\n      const sourceReference = [vars.application_number, vars.registration_reference, vars.unique_id, vars.reference, vars.complaint_reference]\n        .find((v) =\u003e typeof v === \"string\" \u0026\u0026 v.length \u003e 0) as string | undefined;\n      const sourceRoute = await resolveSourceRoute(admin, entity_type, entity_id);\n      // Placeholder integrity: a published template that references a token the\n      // payload does not carry must fail loudly (retryable) rather than silently\n      // rendering an incomplete regulatory message.\n      const missingTokensFor = (channel: string): string[] =\u003e {\n        const tpl = channel === \"email\" ? emailTpl : channel === \"sms\" ? smsTpl : inAppTpl;\n        if (!tpl || tpl.variables.length === 0) return [];\n        const missing = new Set([\n          ...unresolvedTokens(tpl.subject, vars),\n          ...unresolvedTokens(tpl.body, vars),\n        ]);\n        // Only tokens the template declares are treated as required; system tokens\n        // (cta_url, support_email, …) stay optional and are stripped as before.\n        // DEF-E3-08: a token the template uses only inside its own\n        // {{#token}}…{{/token}} section is optional by the template's design.\n        const text = `${tpl.subject || \"\"}\\n${tpl.body || \"\"}`;\n        return [...missing].filter((t) =\u003e tpl.variables.includes(t) \u0026\u0026 !tokenOnlyInOwnSection(text, t));\n      };\n\n\n\n      // E4-B1: three-state origin (genuine / qa / unknown). Anything but genuine holds external email.\n      const originDecision = await resolveEmailOrigin(admin, { entityType: entity_type, entityId: entity_id, payload });\n      const qaOrigin = originDecision.origin !== \"genuine\";\n      const originCode = originHoldCode(originDecision) || \"qa_suppressed\";\n      const originDetails = { reason: originDecision.origin === \"qa\" ? \"qa_origin_email_suppressed\" : originDecision.reason, origin: originDecision.origin };\n      // S14 (DEF-E4-13): an event of QA origin is shown in-app only to QA identities, so\n      // certification activity never appears in a genuine administrator's notices.\n      // Genuine events are untouched; this only ever withholds.\n      let qaRecipientIds: Set\u003cstring\u003e | null = null;\n      if (originDecision.origin === \"qa\") {\n        const ids = recipients.filter((r) =\u003e !r.startsWith(\"email:\"));\n        const { data: reg } = ids.length ? await admin.from(\"qa_identity_registry\").select(\"user_id\").in(\"user_id\", ids) : { data: [] as any[] };\n        qaRecipientIds = new Set((reg || []).map((r: any) =\u003e String(r.user_id)));\n      }\n      for (const userId of recipients) {\n        if (qaRecipientIds \u0026\u0026 !userId.startsWith(\"email:\") \u0026\u0026 !qaRecipientIds.has(userId)) {\n          summary.skipped++;\n          await admin.from(\"notification_dispatch_log\").insert({\n            event_key: dispatchCfg.eventKey, entity_type: entity_type || null, entity_id: entity_id || null,\n            recipient_user_id: userId, channel: \"in_app\", status: \"skipped\",\n            dedupe_key: [event_key, entity_type || \"-\", entity_id || \"-\", userId, \"qa_hold\", dedupeBucket].join(\"|\"),\n            error: \"qa_origin_recipient_withheld\", error_details: { reason: \"qa_origin_non_qa_recipient\" },\n          });\n          continue;\n        }\n        const isDirectEmail = userId.startsWith(\"email:\");\n        const pref = isDirectEmail ? null : await effectivePreference(admin, userId, dispatchCfg.eventKey);\n        for (const channel of channels) {\n        const dedupeKey = [event_key, entity_type || \"-\", entity_id || \"-\", userId, channel, dedupeBucket].join(\"|\");\n        const { data: insertedRow, error: dedupeErr } = await admin\n          .from(\"notification_dispatch_log\")\n          .insert({\n            event_key: dispatchCfg.eventKey,\n            entity_type: entity_type || null,\n            entity_id: entity_id || null,\n            recipient_user_id: isDirectEmail ? null : userId,\n            channel,\n            dedupe_key: dedupeKey,\n            status: \"queued\",\n            queued_at: new Date().toISOString(),\n            provider: channel === \"email\" ? \"smtp\" : \"in_app\",\n            reminder_window: reminder_window || null,\n            subject: channel === \"email\" ? emailSubject : title,\n            rendered_content: channel === \"email\" ? emailBody : message,\n            template_id: templateIdFor(channel),\n            template_version: templateVersionFor(channel),\n            used_fallback_template: usedFallbackFor(channel),\n            payload: {\n              vars,\n              event_key: dispatchCfg.eventKey,\n              entity_type,\n              entity_id,\n              delivery_frequency: deliveryFrequency,\n              failure_escalation: failureEscalation,\n            },\n          })\n          .select(\"id\")\n          .maybeSingle();\n        if (dedupeErr) {\n          summary.skipped++;\n          continue;\n        }\n        const logId = insertedRow?.id;\n\n        // Placeholder integrity gate: fail safe and retryable, naming the tokens.\n        const missingTokens = missingTokensFor(channel);\n        // E3-N7: trusted QA origin is decided BEFORE template validation for\n        // external email, so a template defect can never leave a QA email row\n        // \"failed / retrying\". In-app handling is unchanged.\n        const gate = emailGateDecision(channel, qaOrigin, missingTokens);\n        if (gate === \"qa_suppressed\") {\n          summary.skipped++;\n          await admin\n            .from(\"notification_dispatch_log\")\n            .update({ status: \"skipped\", error: originCode, error_details: originDetails, last_attempt_at: new Date().toISOString() })\n            .eq(\"id\", logId);\n          continue;\n        }\n        if (gate === \"template_failure\") {\n          summary.skipped++;\n          console.error(\"unresolved_required_placeholder\", dispatchCfg.eventKey, channel, missingTokens);\n          await admin\n            .from(\"notification_dispatch_log\")\n            .update({\n              status: \"failed\",\n              error: `unresolved_required_placeholder: ${missingTokens.join(\",\")}`,\n              error_details: {\n                reason: \"unresolved_required_placeholder\",\n                channel,\n                missing_tokens: missingTokens,\n              },\n              attempts: 1,\n              retry_count: 0,\n              failed_at: new Date().toISOString(),\n              last_attempt_at: new Date().toISOString(),\n              next_attempt_at: new Date(Date.now() + 15 * 60_000).toISOString(),\n            })\n            .eq(\"id\", logId);\n          continue;\n        }\n\n        // Preference gate — mandatory notifications are already forced on by the resolver.\n\n        if (!channelAllowed(pref, channel)) {\n          summary.skipped++;\n          await admin\n            .from(\"notification_dispatch_log\")\n            .update({\n              status: \"skipped\",\n              error: \"recipient_preference_opted_out\",\n              error_details: { reason: \"recipient_preference_opted_out\", channel, preference: pref },\n              last_attempt_at: new Date().toISOString(),\n            })\n            .eq(\"id\", logId);\n          continue;\n        }\n\n        // Delivery frequency rule from the event configuration. Non-immediate\n        // frequencies hand the email off to the hourly/daily digest worker; the\n        // in-app record is still written so the inbox stays current. Critical and\n        // high severity events are always immediate (regulatory requirement).\n        if (\n          channel === \"email\"\n          \u0026\u0026 deliveryFrequency !== \"immediate\"\n          \u0026\u0026 severity !== \"critical\"\n          \u0026\u0026 severity !== \"high\"\n        ) {\n          summary.skipped++;\n          await admin\n            .from(\"notification_dispatch_log\")\n            .update({\n              status: \"skipped\",\n              error: \"deferred_to_digest\",\n              error_details: { reason: \"deferred_to_digest\", frequency: deliveryFrequency, channel },\n              last_attempt_at: new Date().toISOString(),\n            })\n            .eq(\"id\", logId);\n          continue;\n        }\n\n\n        try {\n          if (channel === \"in_app\") {\n            if (isDirectEmail) {\n              summary.skipped++;\n              await admin\n                .from(\"notification_dispatch_log\")\n                .update({ status: \"skipped\", error: \"direct_email_in_app_unsupported\", last_attempt_at: new Date().toISOString() })\n                .eq(\"id\", logId);\n              continue;\n            }\n            const { data: createdRow, error } = await admin.from(\"notifications\").insert({\n              user_id: userId,\n              title,\n              message,\n              preview: buildPreview(message),\n              type: dispatchCfg.cfg.notification_type || \"info\",\n              entity_type: entity_type || null,\n              entity_id: entity_id || null,\n              source_reference: sourceReference || null,\n              source_route: sourceRoute,\n              channel: \"in_app\",\n              status: \"unread\",\n              delivery_status: \"delivered\",\n              event_key,\n              dedupe_key: `${dedupeKey}|inapp`,\n              severity,\n              category,\n              module,\n              system_required: pref?.system_required === true,\n              action_required: category === \"action_required\",\n              template_id: templateIdFor(\"in_app\"),\n              template_version: templateVersionFor(\"in_app\"),\n              metadata: { event_key: dispatchCfg.eventKey, reminder_window: reminder_window || null },\n            }).select(\"id\").maybeSingle();\n            if (error) throw error;\n            await admin\n              .from(\"notification_dispatch_log\")\n              .update({\n                status: \"delivered\",\n                notification_id: createdRow?.id || null,\n                sent_at: new Date().toISOString(),\n                delivered_at: new Date().toISOString(),\n                last_attempt_at: new Date().toISOString(),\n              })\n              .eq(\"id\", logId);\n            if (createdRow?.id) {\n              await admin.rpc(\"log_notification_audit\", {\n                _action: \"NOTIFICATION_CREATED\",\n                _notification_ids: [createdRow.id],\n                _metadata: { event_key: dispatchCfg.eventKey, channel: \"in_app\", severity, category },\n              });\n            }\n            summary.sent++;\n          } else if (channel === \"email\") {\n            if (qaOrigin) {\n              summary.skipped++;\n              await admin\n                .from(\"notification_dispatch_log\")\n                .update({ status: \"skipped\", error: originCode, error_details: originDetails, last_attempt_at: new Date().toISOString() })\n                .eq(\"id\", logId);\n              continue;\n            }\n            const email = isDirectEmail\n              ? userId.slice(\"email:\".length)\n              : await resolveRecipientEmail(admin, userId);\n            if (!email) {\n              summary.skipped++;\n              await admin\n                .from(\"notification_dispatch_log\")\n                .update({ status: \"skipped\", error: \"no_email\", error_details: { reason: \"no_email\" }, last_attempt_at: new Date().toISOString() })\n                .eq(\"id\", logId);\n              continue;\n            }\n            await admin\n              .from(\"notification_dispatch_log\")\n              .update({ recipient_email: email, status: \"processing\" })\n              .eq(\"id\", logId);\n            // send-notification updates the log row (sent_at / error / retry_count) when dispatch_log_id is supplied.\n            try {\n              await admin.functions.invoke(\"send-notification\", {\n                body: {\n                  type: \"email\",\n                  to: email,\n                  subject: emailSubject,\n                  body: emailBody,\n                  html: emailHtml,\n                  dispatch_log_id: logId,\n                },\n              });\n            } catch (e: any) {\n              console.error(\"send-notification email failed\", e?.message || e);\n              await admin\n                .from(\"notification_dispatch_log\")\n                .update({\n                  status: \"failed\",\n                  error: String(e?.message || e).slice(0, 500),\n                  error_details: { message: String(e?.message || e).slice(0, 500), channel: \"email\" },\n                  failed_at: new Date().toISOString(),\n                  last_attempt_at: new Date().toISOString(),\n                })\n                .eq(\"id\", logId);\n              summary.failed++;\n              continue;\n            }\n            // Mirror to in-app inbox so users see the email even if SMTP fails silently\n            const { data: emailRow } = await admin.from(\"notifications\").insert({\n              user_id: isDirectEmail ? null : userId,\n              title: emailSubject,\n              message: emailBody,\n              preview: buildPreview(emailBody),\n              type: dispatchCfg.cfg.notification_type || \"info\",\n              entity_type: entity_type || null,\n              entity_id: entity_id || null,\n              source_reference: sourceReference || null,\n              source_route: sourceRoute,\n              channel: \"email\",\n              status: \"unread\",\n              delivery_status: \"queued\",\n              event_key,\n              dedupe_key: `${dedupeKey}|email`,\n              severity,\n              category,\n              module,\n              system_required: pref?.system_required === true,\n              template_id: templateIdFor(\"email\"),\n              template_version: templateVersionFor(\"email\"),\n              metadata: { event_key: dispatchCfg.eventKey, recipient_email: email },\n            }).select(\"id\").maybeSingle();\n            if (emailRow?.id) {\n              await admin.from(\"notification_dispatch_log\").update({ notification_id: emailRow.id }).eq(\"id\", logId);\n              await admin.rpc(\"log_notification_audit\", {\n                _action: \"NOTIFICATION_CREATED\",\n                _notification_ids: [emailRow.id],\n                _metadata: { event_key: dispatchCfg.eventKey, channel: \"email\", severity, category },\n              });\n            }\n            summary.sent++;\n          } else if (channel === \"sms\") {\n            // No SMS provider is configured for this deployment. Record the\n            // attempt honestly as skipped rather than leaving a queued row that\n            // would look like a pending or successful send.\n            summary.skipped++;\n            await admin\n              .from(\"notification_dispatch_log\")\n              .update({\n                status: \"skipped\",\n                provider: \"none\",\n                error: SMS_UNAVAILABLE_REASON,\n                error_details: { reason: SMS_UNAVAILABLE_REASON, channel: \"sms\" },\n                last_attempt_at: new Date().toISOString(),\n              })\n              .eq(\"id\", logId);\n            continue;\n          } else {\n            summary.skipped++;\n            await admin\n              .from(\"notification_dispatch_log\")\n              .update({\n                status: \"skipped\",\n                error: \"unsupported_channel\",\n                error_details: { reason: \"unsupported_channel\", channel },\n                last_attempt_at: new Date().toISOString(),\n              })\n              .eq(\"id\", logId);\n            continue;\n          }\n\n        } catch (e: any) {\n          console.error(\"dispatch failure\", event_key, userId, channel, e?.message || e);\n          await admin\n            .from(\"notification_dispatch_log\")\n            .update({ status: \"failed\", error: String(e?.message || e).slice(0, 500), last_attempt_at: new Date().toISOString() })\n            .eq(\"id\", logId);\n          summary.failed++;\n        }\n      }\n      }\n    }\n\n    return new Response(JSON.stringify({ ok: true, event_key, ...summary }), {\n      status: 200,\n      headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n    });\n  } catch (e: any) {\n    console.error(\"dispatch-notification-event fatal\", e?.message || e);\n    return new Response(JSON.stringify({ ok: false, error: String(e?.message || e), ...summary }), {\n      status: 200,\n      headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n    });\n  }\n})"
                  },
                  "startColumn": 1,
                  "startLine": 1021
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astOperation/v1": "5b41609b83c8d96a29433fc61f60274101af55bacd9aae99a3d2cbbbe60e9b85",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "9e32ccef95bc40462db67b431b035783bea7fe304028a399fe05315b1f851efc",
            "lovable/primaryLocation/v1": "5c897717320217bc963f61dc9ee9b12a05810e9ca0a8e8ccade56a166f9dada6",
            "lovable/unconfirmedRescans/v1": "1",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/dispatch-notification-event/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_088fb39262bb3469",
        "category": "abusable_endpoints",
        "name": "Anyone can learn when an address hit the code limit",
        "description": "Anyone can learn when an address has hit the code limit, so applicants' verification activity is exposed.",
        "details": "Entry: Anyone can submit an email address for a registration code; the request uses that address for a private OTP-history count without requiring a signed-in session.\nOperation: When the private count reaches the threshold, the action returns a distinct response revealing the address's recent verification-code activity.\nImpact: The login_2fa branch (lines 56-59) verifies bearer claims and rebinds the email to the token, so a caller can only count their own rows; the default registration branch performs the identical service-role count for a request-named address and returns the distinct over-limit branch, bypassing that credential gate.\n\nLocation: supabase/functions/send-registration-otp/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T10:41:48.368863101Z",
        "metadata": {
          "attack_path": {
            "entry": "Anyone can submit an email address for a registration code; the request uses that address for a private OTP-history count without requiring a signed-in session.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 11,
                    "startLine": 42
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 9,
                    "startLine": 43
                  }
                }
              }
            ],
            "impact": "The login_2fa branch (lines 56-59) verifies bearer claims and rebinds the email to the token, so a caller can only count their own rows; the default registration branch performs the identical service-role count for a request-named address and returns the distinct over-limit branch, bypassing that credential gate.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 86,
                    "snippet": {
                      "text": "return new Response(\n        JSON.stringify({ error: \"Too many OTP requests. Please try again later.\" }),\n        {\n          status: 200,\n          headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n        }\n      );"
                    },
                    "startColumn": 7,
                    "startLine": 80
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 4,
                    "endLine": 223,
                    "snippet": {
                      "text": "try {\n    const supabaseAdmin = createClient(\n      Deno.env.get(\"SUPABASE_URL\")!,\n      Deno.env.get(\"SUPABASE_SERVICE_ROLE_KEY\")!\n    );\n\n    const requestBody = await req.json();\n    const { channel = \"email\", purpose = \"registration\" } = requestBody;\n    let email = requestBody.email;\n\n    // Sign-in codes go only to the signed-in caller's own address, taken from\n    // the verified token; a requested address is ignored.\n    if (purpose === \"login_2fa\") {\n      const authHeader = req.headers.get(\"Authorization\") || \"\";\n      const unauthorized = () =\u003e new Response(JSON.stringify({ error: \"Unauthorized\" }), {\n        status: 401, headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n      });\n      if (!authHeader.startsWith(\"Bearer \")) return unauthorized();\n      const authClient = createClient(Deno.env.get(\"SUPABASE_URL\")!, Deno.env.get(\"SUPABASE_ANON_KEY\")!, {\n        global: { headers: { Authorization: authHeader } }, auth: { persistSession: false },\n      });\n      const { data: claimsData, error: claimsErr } = await authClient.auth.getClaims(authHeader.slice(\"Bearer \".length));\n      const binding = claimsErr ? null : sessionBindingFromClaims(claimsData?.claims as Record\u003cstring, unknown\u003e | undefined);\n      if (!binding) return unauthorized();\n      email = binding.email;\n    }\n\n    if (!email || typeof email !== \"string\") {\n      return new Response(JSON.stringify({ error: \"Email is required\" }), {\n        status: 400,\n        headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n      });\n    }\n\n    // Rate limit: max 5 OTPs per email per hour\n    const oneHourAgo = new Date(Date.now() - 60 * 60 * 1000).toISOString();\n    const { count } = await supabaseAdmin\n      .from(\"otp_verifications\")\n      .select(\"id\", { count: \"exact\", head: true })\n      .eq(\"user_email\", email)\n      .eq(\"channel\", channel)\n      .eq(\"purpose\", purpose)\n      .gte(\"created_at\", oneHourAgo);\n\n    if ((count || 0) \u003e= 5) {\n      return new Response(\n        JSON.stringify({ error: \"Too many OTP requests. Please try again later.\" }),\n        {\n          status: 200,\n          headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n        }\n      );\n    }\n\n    const otp = generateOTP();\n    const codeHash = await hashCode(otp);\n    const expiresAt = new Date(Date.now() + 10 * 60 * 1000).toISOString(); // 10 min\n\n    // Store OTP\n    const { error: insertError } = await supabaseAdmin\n      .from(\"otp_verifications\")\n      .insert({\n        user_email: email,\n        channel,\n          purpose,\n        code_hash: codeHash,\n        expires_at: expiresAt,\n      });\n\n    if (insertError) {\n      console.error(\"OTP insert error:\", insertError);\n      return new Response(JSON.stringify({ error: \"Failed to generate OTP\" }), {\n        status: 200,\n        headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n      });\n    }\n\n    // Send the OTP via Lovable transactional email (send-transactional-email).\n    // We REQUIRE actual delivery success — never claim success if the email failed.\n    let emailDelivered = false;\n    let providerError: string | null = null;\n    const providerStatus: number | null = null;\n\n    // QA-only: @qa.olras.invalid addresses cannot receive mail. While the\n    // capture switch is on, the code goes to a service-role-only mailbox that\n    // only a super admin can read (qa_registration_otp_read). Expiry,\n    // single-use verification and rate limiting above are unchanged.\n    const isQaAddress = /^[^@\\s]+@qa\\.olras\\.invalid$/i.test(email.trim());\n    if (isQaAddress \u0026\u0026 channel === \"email\") {\n      const { data: cfg } = await supabaseAdmin.from(\"qa_otp_capture_settings\").select(\"enabled\").eq(\"id\", true).maybeSingle();\n      if (!cfg?.enabled) {\n        return new Response(JSON.stringify({ error: \"Verification email could not be sent. Please contact support or try again later.\" }), { status: 200, headers: { ...corsHeaders, \"Content-Type\": \"application/json\" } });\n      }\n      const { error: capErr } = await supabaseAdmin.from(\"qa_registration_otp_capture\").insert({ user_email: email.trim(), purpose, code: otp, expires_at: expiresAt });\n      if (capErr) {\n        console.error(\"QA OTP capture failed\");\n        return new Response(JSON.stringify({ error: \"Failed to generate OTP\" }), { status: 200, headers: { ...corsHeaders, \"Content-Type\": \"application/json\" } });\n      }\n      return new Response(JSON.stringify({ success: true, message: \"Verification code sent\" }), { status: 200, headers: { ...corsHeaders, \"Content-Type\": \"application/json\" } });\n    }\n\n    if (channel === \"email\") {\n      try {\n        const purposeLabels: Record\u003cstring, string\u003e = {\n          registration: 'Registration verification',\n          login_2fa: 'Sign-in verification',\n          enable_2fa: 'Two-factor authentication setup',\n          disable_2fa: 'Two-factor authentication removal',\n        };\n        const label = purposeLabels[purpose] || 'Verification';\n        const subject = `Verification code | ${label}`;\n        const text = `Verification code: ${otp}\\n\\nThis code is required to complete ${label.toLowerCase()} and is valid for 10 minutes.\\n\\nDo not share this code with any person. The Authority will never ask you to disclose it. If you did not request this code, no action is required.`;\n        const branding = await loadEmailBranding(supabaseAdmin);\n        const html = renderBrandedEmail({\n          appName: branding.appName,\n          logoUrl: branding.logoUrl,\n          tagline: branding.tagline,\n          brandColor: branding.brandColor,\n          eyebrow: label,\n          heading: \"Verification code\",\n          intro: `Please enter the code below to complete ${label.toLowerCase()}. The code is valid for 10 minutes from the time of this message.`,\n          code: otp,\n          codeCaption: \"Valid for 10 minutes\",\n          paragraphs: [\n            \"Do not share this code with any person. The Authority and its officers will never ask you to disclose it.\",\n            \"If you did not request this code, no action is required and the code will expire automatically.\",\n          ],\n\n          supportEmail: branding.supportEmail,\n          supportPhone: branding.supportPhone,\n          footerText: branding.footerText || undefined,\n        });\n\n        // Canonical provider routing: Resend primary, existing SMTP fallback.\n        const emailConfig = await loadEmailDeliveryConfig(supabaseAdmin);\n        // E4-B1: sign-in codes carry an origin like every other email.\n        const otpOrigin = await resolveEmailOrigin(supabaseAdmin, { to: email, payload: { email } });\n        const sendResult = await sendEmailWithFallback(emailConfig, {\n          to: email,\n          subject,\n          text,\n          html,\n          origin: otpOrigin,\n        });\n        if (sendResult.success) {\n          emailDelivered = true;\n        } else {\n          providerError = `Email send failed: ${sendResult.error || \"unknown provider error\"}`;\n          console.error(providerError);\n        }\n\n      } catch (emailErr) {\n        providerError = `Email send threw: ${(emailErr as Error).message}`;\n        console.error(providerError);\n      }\n    } else {\n      // Non-email channels not implemented yet\n      providerError = `Channel '${channel}' is not configured for delivery`;\n    }\n\n    if (!emailDelivered) {\n      return new Response(\n        JSON.stringify({\n          error:\n            providerError ||\n            \"Verification email could not be sent. Please contact support or try again later.\",\n          provider_status: providerStatus,\n        }),\n        {\n          status: 200,\n          headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n        },\n      );\n    }\n\n    return new Response(\n      JSON.stringify({ success: true, message: \"Verification code sent\" }),\n      {\n        status: 200,\n        headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n      },\n    );\n  } catch (error) {\n    console.error(\"Send OTP error:\", error);\n    return new Response(JSON.stringify({ error: error.message }), {\n      status: 500,\n      headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n    });\n  }"
                    },
                    "startColumn": 3,
                    "startLine": 35
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "When the private count reaches the threshold, the action returns a distinct response revealing the address's recent verification-code activity.",
            "operation_kind": "return",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 86,
                    "snippet": {
                      "text": "return new Response(\n        JSON.stringify({ error: \"Too many OTP requests. Please try again later.\" }),\n        {\n          status: 200,\n          headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n        }\n      );"
                    },
                    "startColumn": 7,
                    "startLine": 80
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Private data can be read without checking who is asking",
          "control_id": "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
            "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1"
          ],
          "control_threat": "An anonymous caller reads or changes another user's data through a handler.\n",
          "control_title": "Server handlers touching private data verify the caller",
          "finding_family_key": "supabase/functions/send-registration-otp/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/send-registration-otp/index.ts"
                },
                "region": {
                  "endColumn": 9,
                  "endLine": 86,
                  "snippet": {
                    "text": "return new Response(\n        JSON.stringify({ error: \"Too many OTP requests. Please try again later.\" }),\n        {\n          status: 200,\n          headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n        }\n      );"
                  },
                  "startColumn": 7,
                  "startLine": 80
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "172b74feca388ecf356efcd671b84a7d806adfcc34337f9b1278d3fc343432e9",
            "lovable/astOperation/v1": "03d9c436b121b0b8a95e9e92d7c885e0c062515ffb63108c8873d57c7c4077fa",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "bc46459f8c65d33b613cb85c40dca81e84db90b0b18e74865e5217f0b1c96d1f",
            "lovable/previousFindingRecheck/v1": "lov_finding_088fb39262bb3469",
            "lovable/previousScanIdentity/v1": "lov_finding_088fb39262bb3469",
            "lovable/primaryLocation/v1": "bc22f320240dc8102ab00b511eca3d610603c200d821c0c9b8e22c70dedbf0ca",
            "lovable/unconfirmedRescans/v1": "1",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "a4966242-3f36-4883-9805-e63b77eb2b36"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/send-registration-otp/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "CLIENT_SIDE_AUTH",
        "internal_id": "lov_finding_0a36c92fcdcd607e",
        "category": "access_control",
        "name": "Any signed-in user can mark their documents approved",
        "description": "Any signed-in user can mark their own files as verified or accepted, so reviewers may rely on approvals that never happened.",
        "details": "Entry: A signed-in document owner can directly update their own row's verification_status and acceptance_status because authenticated users have table write privileges and the UPDATE policy allows owners to write their rows without restricting these decision fields.\nOperation: Directly update verification_status or acceptance_status on the owner's document group outside the permission-checked review routines.\nImpact: Table-wide UPDATE grant plus owner-scoped UPDATE policy let a document owner write verification_status/acceptance_status on their own row; the values persist in document_groups and are returned to staff through the document register (dms_search_documents).\n\nLocation: public.document_groups",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:50:25.94455264Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in document owner can directly update their own row's verification_status and acceptance_status because authenticated users have table write privileges and the UPDATE policy allows owners to write their rows without restricting these decision fields.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260616094545_f5f3386f-cb54-496f-84fc-a0e210fed21d.sql"
                  },
                  "region": {
                    "endColumn": 83,
                    "endLine": 15,
                    "startColumn": 1,
                    "startLine": 15
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260616094545_f5f3386f-cb54-496f-84fc-a0e210fed21d.sql"
                  },
                  "region": {
                    "endColumn": 77,
                    "endLine": 79,
                    "startColumn": 1,
                    "startLine": 76
                  }
                }
              }
            ],
            "impact": "Table-wide UPDATE grant plus owner-scoped UPDATE policy let a document owner write verification_status/acceptance_status on their own row; the values persist in document_groups and are returned to staff through the document register (dms_search_documents).",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260616094545_f5f3386f-cb54-496f-84fc-a0e210fed21d.sql"
                  },
                  "region": {
                    "endLine": 17,
                    "startColumn": 1,
                    "startLine": 17
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/documents/DocumentRegister.tsx"
                  },
                  "region": {
                    "endColumn": 19,
                    "endLine": 163,
                    "snippet": {
                      "text": "useMemo(() =\u003e [\n    {\n      id: 'reference', header: 'Reference', mandatory: true, priority: 1, width: '160px',\n      accessor: (r) =\u003e r.document_reference ?? '',\n      cell: (r) =\u003e (\n        \u003cLink to={`/documents/registry/${r.id}`} className=\"font-mono text-xs text-primary hover:underline\"\u003e\n          {r.document_reference ?? 'Not referenced'}\n        \u003c/Link\u003e\n      ),\n    },\n    {\n      id: 'name', header: 'Document', priority: 1, minWidth: '240px', truncate: true,\n      accessor: (r) =\u003e r.display_name ?? r.file_name ?? '',\n      cell: (r) =\u003e (\n        \u003cdiv className=\"min-w-0\"\u003e\n          \u003cdiv className=\"truncate font-medium\"\u003e{r.display_name || r.file_name || 'Untitled document'}\u003c/div\u003e\n          \u003cdiv className=\"truncate text-[11px] text-muted-foreground\"\u003e\n            {r.file_name || '—'} · {formatDocumentSize(r.file_size)}\n            {r.current_version ? ` · version ${r.current_version}` : ''}\n          \u003c/div\u003e\n        \u003c/div\u003e\n      ),\n    },\n    {\n      id: 'type', header: 'Type', priority: 2, minWidth: '170px',\n      accessor: (r) =\u003e r.category_name ?? r.document_type ?? '',\n      cell: (r) =\u003e (\n        \u003cdiv className=\"min-w-0 text-sm\"\u003e\n          \u003cdiv className=\"truncate\"\u003e{r.category_name || 'Unclassified'}\u003c/div\u003e\n          {r.type_code \u0026\u0026 \u003cdiv className=\"truncate text-[11px] text-muted-foreground\"\u003e{r.type_code}\u003c/div\u003e}\n        \u003c/div\u003e\n      ),\n    },\n    {\n      id: 'context', header: 'Linked to', priority: 2, minWidth: '190px',\n      accessor: (r) =\u003e sup(r.id).entityName ?? r.source_record_type ?? '',\n      cell: (r) =\u003e (\n        \u003cdiv className=\"min-w-0 text-sm\"\u003e\n          \u003cdiv className=\"truncate\"\u003e{sup(r.id).entityName || 'No owning entity'}\u003c/div\u003e\n          \u003cdiv className=\"truncate text-[11px] text-muted-foreground\"\u003e\n            {presentContextType(r.source_record_type)}\n          \u003c/div\u003e\n        \u003c/div\u003e\n      ),\n    },\n    {\n      id: 'classification', header: 'Sensitivity', priority: 2, minWidth: '150px',\n      accessor: (r) =\u003e r.confidentiality_classification ?? '',\n      cell: (r) =\u003e \u003cDmsBadge presented={presentConfidentiality(r.confidentiality_classification)} /\u003e,\n    },\n    {\n      id: 'publication', header: 'Publication', priority: 3, minWidth: '150px', defaultVisible: false,\n      accessor: (r) =\u003e r.publication_eligibility ?? '',\n      cell: (r) =\u003e \u003cDmsBadge presented={presentPublication(r.publication_eligibility)} /\u003e,\n    },\n    {\n      id: 'verification', header: 'Verification', priority: 2, minWidth: '150px',\n      accessor: (r) =\u003e r.verification_status ?? '',\n      cell: (r) =\u003e \u003cDmsBadge presented={presentVerification(r.verification_status)} /\u003e,\n    },\n    {\n      id: 'acceptance', header: 'Acceptance', priority: 2, minWidth: '150px',\n      accessor: (r) =\u003e r.acceptance_status ?? '',\n      cell: (r) =\u003e \u003cDmsBadge presented={presentAcceptance(r.acceptance_status)} /\u003e,\n    },\n    {\n      id: 'scan', header: 'File safety', priority: 3, minWidth: '150px',\n      accessor: (r) =\u003e sup(r.id).scanStatus,\n      cell: (r) =\u003e \u003cDmsBadge presented={presentScan(sup(r.id).scanStatus)} /\u003e,\n    },\n    {\n      id: 'hold', header: 'Legal hold', priority: 3, minWidth: '130px',\n      accessor: (r) =\u003e sup(r.id).legalHoldStatus,\n      cell: (r) =\u003e \u003cDmsBadge presented={presentLegalHold(sup(r.id).legalHoldStatus)} /\u003e,\n    },\n    {\n      id: 'owner', header: 'Owner / uploader', priority: 3, minWidth: '180px', truncate: true,\n      accessor: (r) =\u003e sup(r.id).ownerName ?? '',\n      cell: (r) =\u003e \u003cspan className=\"text-sm\"\u003e{sup(r.id).ownerName || 'Not recorded'}\u003c/span\u003e,\n    },\n    {\n      id: 'updated', header: 'Last updated', priority: 2, minWidth: '160px',\n      accessor: (r) =\u003e r.updated_at ?? '',\n      cell: (r) =\u003e \u003cspan className=\"text-xs text-muted-foreground\"\u003e{r.updated_at ? formatDateTime(r.updated_at) : '—'}\u003c/span\u003e,\n    },\n    {\n      id: 'status', header: 'Record status', priority: 2, minWidth: '140px',\n      accessor: (r) =\u003e r.document_status ?? '',\n      cell: (r) =\u003e (\n        \u003cDmsBadge\n          presented={presentDocumentStatus(\n            sup(r.id).isDeleted ? 'deleted' : r.document_status ?? 'available',\n          )}\n        /\u003e\n      ),\n    },\n    // eslint-disable-next-line react-hooks/exhaustive-deps\n  ], [supplement])"
                    },
                    "startColumn": 54,
                    "startLine": 66
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Directly update verification_status or acceptance_status on the owner's document group outside the permission-checked review routines.",
            "operation_kind": "update",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260616094545_f5f3386f-cb54-496f-84fc-a0e210fed21d.sql"
                  },
                  "region": {
                    "endLine": 17,
                    "startColumn": 1,
                    "startLine": 17
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Users can award themselves a role, money, or a win",
          "control_id": "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1",
          "control_ids": [
            "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1"
          ],
          "control_threat": "The caller supplies the answer and the server records it, so a user awards themselves privilege, money, or a win.\n",
          "control_title": "Decisions that grant value or privilege derive from server state",
          "finding_family_key": "supabase/migrations/20260616094545_f5f3386f-cb54-496f-84fc-a0e210fed21d.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260616094545_f5f3386f-cb54-496f-84fc-a0e210fed21d.sql"
                },
                "region": {
                  "endLine": 17,
                  "startColumn": 1,
                  "startLine": 17
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "0c3544de700ae634e2573117d252d75e8421f38d258f1731452574b35915f7bd",
            "lovable/astImpactContext/v1": "709eaecf14bcc30d62efcc1c8a635bca8a3f4feae73ee5e28a9240510f70fb6b",
            "lovable/astImpactSymbol/v1": "8330812470fe94118c75b2b1b000110bbbc85f478eaade0cc83be47fec695851",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_0a36c92fcdcd607e",
            "lovable/previousScanIdentity/v1": "lov_finding_0a36c92fcdcd607e",
            "lovable/primaryLocation/v1": "59549d9b4c0df3c594e333dc76b17cf862f30c3a8c4ac20b78ab7a1f26b1b60d",
            "lovable/unconfirmedRescans/v1": "1",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "public.document_groups",
          "subject_kind": "object"
        }
      },
      {
        "id": "INPUT_VALIDATION",
        "internal_id": "lov_finding_0be1aa8dab89d227",
        "category": "unsafe_input",
        "name": "A settings editor can run code through form activation",
        "description": "A settings editor can run code in another editor’s browser through form activation, so their signed-in session and records can be exposed or changed.",
        "details": "Entry: A settings editor supplies a form name and saves it; another editor activates or deactivates the saved form.\nOperation: SweetAlert renders the activation confirmation with the saved form name in its HTML.\nImpact: The attacker-controlled name is written durably to the shared registration_form_configs table via configSave/rpc config_save and later re-rendered unescaped in Swal.fire html, so injected markup/script executes in the browser of the editor who confirms activation, beyond the writer's own response.\n\nLocation: RegistrationFormBuilder activation confirmation",
        "level": "error",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "A settings editor supplies a form name and saves it; another editor activates or deactivates the saved form.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/RegistrationFormBuilder.tsx"
                  },
                  "region": {
                    "endColumn": 125,
                    "endLine": 555,
                    "startColumn": 19,
                    "startLine": 555
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/RegistrationFormBuilder.tsx"
                  },
                  "region": {
                    "endColumn": 25,
                    "endLine": 298,
                    "startColumn": 7,
                    "startLine": 298
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/RegistrationFormBuilder.tsx"
                  },
                  "region": {
                    "endColumn": 97,
                    "endLine": 326,
                    "startColumn": 7,
                    "startLine": 326
                  }
                }
              }
            ],
            "impact": "The attacker-controlled name is written durably to the shared registration_form_configs table via configSave/rpc config_save and later re-rendered unescaped in Swal.fire html, so injected markup/script executes in the browser of the editor who confirms activation, beyond the writer's own response.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/RegistrationFormBuilder.tsx"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 364,
                    "snippet": {
                      "text": "Swal.fire({\n        title: value ? 'Activate configuration?' : 'Deactivate configuration?',\n        html: value\n          ? `\u003cp\u003e\"\u003cstrong\u003e${name}\u003c/strong\u003e\" will become available for new registrations.\u003c/p\u003e`\n          : `\u003cp\u003e\"\u003cstrong\u003e${name}\u003c/strong\u003e\" will no longer be available for new registrations.\u003c/p\u003e`,\n        icon: 'question',\n        showCancelButton: true,\n        confirmButtonText: value ? 'Yes, activate' : 'Yes, deactivate',\n        cancelButtonText: 'Cancel',\n        confirmButtonColor: value ? '#16A34A' : '#DC2626',\n      })"
                    },
                    "startColumn": 28,
                    "startLine": 354
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/RegistrationFormBuilder.tsx"
                  },
                  "region": {
                    "endColumn": 99,
                    "endLine": 358,
                    "snippet": {
                      "text": "value\n          ? `\u003cp\u003e\"\u003cstrong\u003e${name}\u003c/strong\u003e\" will become available for new registrations.\u003c/p\u003e`\n          : `\u003cp\u003e\"\u003cstrong\u003e${name}\u003c/strong\u003e\" will no longer be available for new registrations.\u003c/p\u003e`"
                    },
                    "startColumn": 15,
                    "startLine": 356
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "SweetAlert renders the activation confirmation with the saved form name in its HTML.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/RegistrationFormBuilder.tsx"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 364,
                    "snippet": {
                      "text": "Swal.fire({\n        title: value ? 'Activate configuration?' : 'Deactivate configuration?',\n        html: value\n          ? `\u003cp\u003e\"\u003cstrong\u003e${name}\u003c/strong\u003e\" will become available for new registrations.\u003c/p\u003e`\n          : `\u003cp\u003e\"\u003cstrong\u003e${name}\u003c/strong\u003e\" will no longer be available for new registrations.\u003c/p\u003e`,\n        icon: 'question',\n        showCancelButton: true,\n        confirmButtonText: value ? 'Yes, activate' : 'Yes, deactivate',\n        cancelButtonText: 'Cancel',\n        confirmButtonColor: value ? '#16A34A' : '#DC2626',\n      })"
                    },
                    "startColumn": 28,
                    "startLine": 354
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Submitted text can run as a script in other users' browsers",
          "control_id": "LOV.IN.BROWSER_OUTPUT_ESCAPING.V1",
          "control_ids": [
            "LOV.IN.BROWSER_OUTPUT_ESCAPING.V1"
          ],
          "control_threat": "An attacker's script runs in another user's session and acts as that user.\n",
          "control_title": "Caller input is escaped before it reaches a browser",
          "finding_family_key": "src/pages/admin/RegistrationFormBuilder.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "handleToggle",
                  "kind": "function",
                  "name": "handleToggle"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/pages/admin/RegistrationFormBuilder.tsx"
                },
                "region": {
                  "endColumn": 9,
                  "endLine": 364,
                  "snippet": {
                    "text": "Swal.fire({\n        title: value ? 'Activate configuration?' : 'Deactivate configuration?',\n        html: value\n          ? `\u003cp\u003e\"\u003cstrong\u003e${name}\u003c/strong\u003e\" will become available for new registrations.\u003c/p\u003e`\n          : `\u003cp\u003e\"\u003cstrong\u003e${name}\u003c/strong\u003e\" will no longer be available for new registrations.\u003c/p\u003e`,\n        icon: 'question',\n        showCancelButton: true,\n        confirmButtonText: value ? 'Yes, activate' : 'Yes, deactivate',\n        cancelButtonText: 'Cancel',\n        confirmButtonColor: value ? '#16A34A' : '#DC2626',\n      })"
                  },
                  "startColumn": 28,
                  "startLine": 354
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "8d0ff550c41054e9ece7fcc4f5065ddf3a7a0b67d1defb9b39f610cdff68ce68",
            "lovable/astImpact/v1": "20c48a08c24371fba5af8314fc3080e48759f3d26e15a5e16a87d0715aedd709",
            "lovable/astImpactContext/v1": "8d0ff550c41054e9ece7fcc4f5065ddf3a7a0b67d1defb9b39f610cdff68ce68",
            "lovable/astImpactSymbol/v1": "750b5251c09b65b2ddaeb581a89891688e4b74c0f2cded555549130dec0f24b1",
            "lovable/astLocation/v1": "3d33d60cc19a17b2b933e6204b2c6c297992320dd06fa1a87edef6d1dadb05ba",
            "lovable/astOperation/v1": "7bef2756367b4d4a52196385caccd2c964be1ad9e365929cc9f08b968eb5fa5b",
            "lovable/astSymbol/v1": "750b5251c09b65b2ddaeb581a89891688e4b74c0f2cded555549130dec0f24b1",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "ba76e50c4000038e39ce1b4e07d05be5414f3f79a1988e99989d4a745d709828",
            "lovable/logicalLocation/v1": "acb5551c30d6ea6843e257dbdf31c62a30d6c51624cc01b979d1651f86190ee3",
            "lovable/primaryLocation/v1": "2322495d5bd39630ae461f3085f808c3aa8f6fe792737a155977c6b64184cecd",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "packet"
          },
          "projected_from_verdict": true,
          "subject": "RegistrationFormBuilder activation confirmation",
          "subject_kind": "object"
        }
      },
      {
        "id": "CLIENT_SIDE_AUTH",
        "internal_id": "lov_finding_0db7b701f3418283",
        "category": "access_control",
        "name": "Any membership manager can grant themselves entity access",
        "description": "Any membership manager can approve their own access to an entity, so they can read that entity's private regulatory records.",
        "details": "Entry: A signed-in user with entity_membership.manage can write any membership row because the direct-write policy has no restriction tying the target user to someone else.\nOperation: Directly update the caller's membership status to APPROVED and assign a membership role.\nImpact: entity_self_profile puts the entity profile, licences, appointments and member list behind an APPROVED in-force membership row for auth.uid(); the eum_manage ALL policy lets any holder of entity_membership.manage write exactly that row for themselves, including status, so the gate is satisfied by their own write.\n\nLocation: public.entity_user_memberships",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T10:11:16.135444582Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in user with entity_membership.manage can write any membership row because the direct-write policy has no restriction tying the target user to someone else.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260820074437_6bc6381a-1ccd-4b02-9ce0-7966fe70eae4.sql"
                  },
                  "region": {
                    "endColumn": 73,
                    "endLine": 90,
                    "startColumn": 1,
                    "startLine": 87
                  }
                }
              }
            ],
            "impact": "entity_self_profile puts the entity profile, licences, appointments and member list behind an APPROVED in-force membership row for auth.uid(); the eum_manage ALL policy lets any holder of entity_membership.manage write exactly that row for themselves, including status, so the gate is satisfied by their own write.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260820074437_6bc6381a-1ccd-4b02-9ce0-7966fe70eae4.sql"
                  },
                  "region": {
                    "endLine": 90,
                    "startColumn": 1,
                    "startLine": 87
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Directly update the caller's membership status to APPROVED and assign a membership role.",
            "operation_kind": "update",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260820074437_6bc6381a-1ccd-4b02-9ce0-7966fe70eae4.sql"
                  },
                  "region": {
                    "endLine": 90,
                    "startColumn": 1,
                    "startLine": 87
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Users can award themselves a role, money, or a win",
          "control_id": "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1",
          "control_ids": [
            "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1"
          ],
          "control_threat": "The caller supplies the answer and the server records it, so a user awards themselves privilege, money, or a win.\n",
          "control_title": "Decisions that grant value or privilege derive from server state",
          "finding_family_key": "supabase/migrations/20260820074437_6bc6381a-1ccd-4b02-9ce0-7966fe70eae4.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260820074437_6bc6381a-1ccd-4b02-9ce0-7966fe70eae4.sql"
                },
                "region": {
                  "endLine": 90,
                  "startColumn": 1,
                  "startLine": 87
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "f3b4233f08924f05b67ce8eddf1bebbede0b631c3369b7131192f732dbaa0a9a",
            "lovable/astImpactContext/v1": "9bd0e7134fef4624b8c2b98aec737073b61196f421cd59d9cc626f8c14d1af95",
            "lovable/astImpactSymbol/v1": "2e3172b7d4f652e62cb0d39c02cdd694fd09ccf0c62e1616bba0ef81eb6deb83",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_0db7b701f3418283",
            "lovable/primaryLocation/v1": "d169400fd9dd353448e8274aaccce7ce74eced17783584a72b6a70546725007f",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "public.entity_user_memberships",
          "subject_kind": "object"
        }
      },
      {
        "id": "INPUT_VALIDATION",
        "internal_id": "lov_finding_0f32d69f370ebec9",
        "category": "unsafe_input",
        "name": "Anyone can make warning exports run formulas",
        "description": "Anyone can put a spreadsheet formula in warning exports, so supervisory staff who open them could expose data or trigger unwanted actions.",
        "details": "Entry: An applicant-role user can supply _data when creating an application; an approved, paid application uses its entity_name or applicant_name as the licensee name shown in warning exports.\nOperation: CSV cells are quoted and quote-escaped, but leading formula characters are not neutralised.\nImpact: Unescaped formula cell originates in an applicant-controlled stored value; realization needs an approved, paid application plus a supervisor exporting and opening the file.\n\nLocation: Prudential early-warning CSV export",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T10:11:16.135444582Z",
        "metadata": {
          "attack_path": {
            "entry": "An applicant-role user can supply _data when creating an application; an approved, paid application uses its entity_name or applicant_name as the licensee name shown in warning exports.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260723080512_f3001359-6117-4c88-8560-e6411ac17af2.sql"
                  },
                  "region": {
                    "startLine": 3
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260723080512_f3001359-6117-4c88-8560-e6411ac17af2.sql"
                  },
                  "region": {
                    "startLine": 23
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260506140213_c8d17df6-70c9-4786-ab7c-242476a5092e.sql"
                  },
                  "region": {
                    "startLine": 64
                  }
                }
              }
            ],
            "impact": "Unescaped formula cell originates in an applicant-controlled stored value; realization needs an approved, paid application plus a supervisor exporting and opening the file.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/supervision/PrudentialEarlyWarnings.tsx"
                  },
                  "region": {
                    "endColumn": 102,
                    "endLine": 114,
                    "snippet": {
                      "text": "String(v ?? '').replace(/\"/g, '\"\"')"
                    },
                    "startColumn": 67,
                    "startLine": 114
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/supervision/PrudentialEarlyWarnings.tsx"
                  },
                  "region": {
                    "endColumn": 15,
                    "endLine": 119,
                    "snippet": {
                      "text": "a.click();"
                    },
                    "startColumn": 5,
                    "startLine": 119
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "CSV cells are quoted and quote-escaped, but leading formula characters are not neutralised.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/supervision/PrudentialEarlyWarnings.tsx"
                  },
                  "region": {
                    "endColumn": 102,
                    "endLine": 114,
                    "snippet": {
                      "text": "String(v ?? '').replace(/\"/g, '\"\"')"
                    },
                    "startColumn": 67,
                    "startLine": 114
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Exported spreadsheets can run formulas planted by others",
          "control_id": "LOV.IN.SPREADSHEET_FORMULA_NEUTRALIZATION.V1",
          "control_ids": [
            "LOV.IN.SPREADSHEET_FORMULA_NEUTRALIZATION.V1"
          ],
          "control_threat": "A value beginning with =, +, -, or @ runs as a formula when the file is opened in a spreadsheet, exfiltrating data or running a command on the viewer's machine.\n",
          "control_title": "Exported cell values cannot be read as spreadsheet formulas",
          "finding_family_key": "supabase/migrations/20260723080512_f3001359-6117-4c88-8560-e6411ac17af2.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "exportCsv",
                  "kind": "function",
                  "name": "exportCsv"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/pages/supervision/PrudentialEarlyWarnings.tsx"
                },
                "region": {
                  "endColumn": 102,
                  "endLine": 114,
                  "snippet": {
                    "text": "String(v ?? '').replace(/\"/g, '\"\"')"
                  },
                  "startColumn": 67,
                  "startLine": 114
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "7c13e1dfe1490f22864db6b44b1fa4335bb38860285a62f5b026cb5927c5167a",
            "lovable/astImpact/v1": "25f315356ebcdd0f2716767c2b8b36b9c843ec388695836e4a30685a655293e0",
            "lovable/astImpactContext/v1": "7c13e1dfe1490f22864db6b44b1fa4335bb38860285a62f5b026cb5927c5167a",
            "lovable/astImpactSymbol/v1": "bac15e526a4b714a92550cb92cceb7761cf37020ea7ce16369f031f3464e8318",
            "lovable/astLocation/v1": "de634044eb7381b4e51f9550ed3c3f9fb4ec77ea87ca2d4b2c5e182a51523ada",
            "lovable/astOperation/v1": "ff088cbd3da143f54a37823993d813ac79fbcf3082b33b0f54b887376670eb23",
            "lovable/astSymbol/v1": "bac15e526a4b714a92550cb92cceb7761cf37020ea7ce16369f031f3464e8318",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "25fecbd29bbbd2d179b704cd33aca275183a226bd4526cb45b8134168b85cf21",
            "lovable/logicalLocation/v1": "f5fd98674e2206c4c875904822b9ebc1733a8f22390cbfe5a63426db8db8421b",
            "lovable/previousFindingRecheck/v1": "lov_finding_0f32d69f370ebec9",
            "lovable/previousScanIdentity/v1": "lov_finding_0f32d69f370ebec9",
            "lovable/primaryLocation/v1": "471186a1289c36320d350d1d32c9091eea93a3d63e47fa2c9e4c01dd35b4a34f",
            "lovable/unconfirmedRescans/v1": "1",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "a4966242-3f36-4883-9805-e63b77eb2b36"
          },
          "projected_from_verdict": true,
          "subject": "Prudential early-warning CSV export",
          "subject_kind": "object"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_116b9dac574308c9",
        "category": "abusable_endpoints",
        "name": "Anyone can check an email's verification status",
        "description": "Anyone can learn whether an email completed registration verification, so private onboarding activity is exposed.",
        "details": "Entry: An unauthenticated visitor submits an email in the public request; the handler reads its body without requiring a user or provider credential.\nOperation: Look up whether the submitted email has a recent verified registration OTP.\nImpact: The public issue action reads otp_verifications through the service-role client; its distinct journey_not_verified, verification_expired, and success branches disclose whether the supplied email has a recent verified registration OTP.\n\nLocation: supabase/functions/registration-file-access/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T07:57:11.685790929Z",
        "metadata": {
          "attack_path": {
            "entry": "An unauthenticated visitor submits an email in the public request; the handler reads its body without requiring a user or provider credential.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/registration-file-access/index.ts"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 35
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/registration-file-access/index.ts"
                  },
                  "region": {
                    "startColumn": 18,
                    "startLine": 40
                  }
                }
              }
            ],
            "impact": "The public issue action reads otp_verifications through the service-role client; its distinct journey_not_verified, verification_expired, and success branches disclose whether the supplied email has a recent verified registration OTP.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/registration-file-access/index.ts"
                  },
                  "region": {
                    "endColumn": 23,
                    "endLine": 75,
                    "snippet": {
                      "text": "admin\n        .from('otp_verifications')\n        .select('id, verified_at')\n        .eq('user_email', email)\n        .eq('channel', 'email')\n        .eq('purpose', 'registration')\n        .not('verified_at', 'is', null)\n        .order('verified_at', { ascending: false })\n        .limit(1)\n        .maybeSingle()"
                    },
                    "startColumn": 35,
                    "startLine": 66
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Look up whether the submitted email has a recent verified registration OTP.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/registration-file-access/index.ts"
                  },
                  "region": {
                    "endColumn": 23,
                    "endLine": 75,
                    "snippet": {
                      "text": "admin\n        .from('otp_verifications')\n        .select('id, verified_at')\n        .eq('user_email', email)\n        .eq('channel', 'email')\n        .eq('purpose', 'registration')\n        .not('verified_at', 'is', null)\n        .order('verified_at', { ascending: false })\n        .limit(1)\n        .maybeSingle()"
                    },
                    "startColumn": 35,
                    "startLine": 66
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Private data can be read without checking who is asking",
          "control_id": "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1",
          "control_ids": [
            "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1"
          ],
          "control_threat": "An anonymous caller reads or changes another user's data through a handler.\n",
          "control_title": "Server handlers touching private data verify the caller",
          "finding_family_key": "supabase/functions/registration-file-access/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/registration-file-access/index.ts"
                },
                "region": {
                  "endColumn": 23,
                  "endLine": 75,
                  "snippet": {
                    "text": "admin\n        .from('otp_verifications')\n        .select('id, verified_at')\n        .eq('user_email', email)\n        .eq('channel', 'email')\n        .eq('purpose', 'registration')\n        .not('verified_at', 'is', null)\n        .order('verified_at', { ascending: false })\n        .limit(1)\n        .maybeSingle()"
                  },
                  "startColumn": 35,
                  "startLine": 66
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "f397ebbac1ebcf76d1da06e3bb25b5521f0e21ab3aa7624814bad169a772373f",
            "lovable/astOperation/v1": "3c187d09790bf96c1d7f0516e8b39a2159e77e94063c77a870ccf41a29558039",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "c5acc58df180482f2a78d7cbf0d3aa1a0a4a72f87fad68edf4d071e5731055bc",
            "lovable/previousFindingRecheck/v1": "lov_finding_116b9dac574308c9",
            "lovable/previousScanIdentity/v1": "lov_finding_116b9dac574308c9",
            "lovable/primaryLocation/v1": "e12a385f059a6faff7e6b57c1e8e4c29b70fd3636f50de8ffa7b28b3e39616fe",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/registration-file-access/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "INPUT_VALIDATION",
        "internal_id": "lov_finding_16e3e894dca03c5a",
        "category": "unsafe_input",
        "name": "A settings editor can run code through item removal",
        "description": "A settings editor can run code in another editor’s browser through item removal, so their signed-in session and records can be exposed or changed.",
        "details": "Entry: A settings editor supplies and saves a master-data item name; another editor opens the confirmation to remove that item.\nOperation: SweetAlert renders the item-removal confirmation using the saved item name as HTML.\nImpact: Item names persist durably through the upsertItem mutation and are re-rendered unescaped into Swal.fire html, so the injected markup executes in another editor's browser when the deletion dialog is opened, an effect beyond the direct response.\n\nLocation: MasterDataManagement item removal confirmation",
        "level": "error",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "A settings editor supplies and saves a master-data item name; another editor opens the confirmation to remove that item.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterDataManagement.tsx"
                  },
                  "region": {
                    "endColumn": 91,
                    "endLine": 329,
                    "startColumn": 39,
                    "startLine": 329
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterDataManagement.tsx"
                  },
                  "region": {
                    "endColumn": 77,
                    "endLine": 144,
                    "startColumn": 52,
                    "startLine": 144
                  }
                }
              }
            ],
            "impact": "Item names persist durably through the upsertItem mutation and are re-rendered unescaped into Swal.fire html, so the injected markup executes in another editor's browser when the deletion dialog is opened, an effect beyond the direct response.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterDataManagement.tsx"
                  },
                  "region": {
                    "endColumn": 7,
                    "endLine": 164,
                    "snippet": {
                      "text": "Swal.fire({\n      title: 'Delete master data item?',\n      html: `\u003cdiv style=\"text-align:left\"\u003eYou are about to permanently delete \u003cb\u003e${it?.name ?? 'this item'}\u003c/b\u003e.${childCount ? `\u003cbr/\u003e\u003cbr/\u003eThis item has \u003cb\u003e${childCount}\u003c/b\u003e child item(s) which may also be affected.` : ''}\u003cbr/\u003e\u003cbr/\u003eThis action cannot be undone.\u003c/div\u003e`,\n      icon: 'warning',\n      showCancelButton: true,\n      confirmButtonText: 'Yes, delete',\n      cancelButtonText: 'Cancel',\n      confirmButtonColor: 'hsl(0 84% 60%)',\n      focusCancel: true,\n    })"
                    },
                    "startColumn": 23,
                    "startLine": 155
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterDataManagement.tsx"
                  },
                  "region": {
                    "endColumn": 107,
                    "endLine": 157,
                    "snippet": {
                      "text": "it?.name ?? 'this item'"
                    },
                    "startColumn": 84,
                    "startLine": 157
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "SweetAlert renders the item-removal confirmation using the saved item name as HTML.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterDataManagement.tsx"
                  },
                  "region": {
                    "endColumn": 7,
                    "endLine": 164,
                    "snippet": {
                      "text": "Swal.fire({\n      title: 'Delete master data item?',\n      html: `\u003cdiv style=\"text-align:left\"\u003eYou are about to permanently delete \u003cb\u003e${it?.name ?? 'this item'}\u003c/b\u003e.${childCount ? `\u003cbr/\u003e\u003cbr/\u003eThis item has \u003cb\u003e${childCount}\u003c/b\u003e child item(s) which may also be affected.` : ''}\u003cbr/\u003e\u003cbr/\u003eThis action cannot be undone.\u003c/div\u003e`,\n      icon: 'warning',\n      showCancelButton: true,\n      confirmButtonText: 'Yes, delete',\n      cancelButtonText: 'Cancel',\n      confirmButtonColor: 'hsl(0 84% 60%)',\n      focusCancel: true,\n    })"
                    },
                    "startColumn": 23,
                    "startLine": 155
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Submitted text can run as a script in other users' browsers",
          "control_id": "LOV.IN.BROWSER_OUTPUT_ESCAPING.V1",
          "control_ids": [
            "LOV.IN.BROWSER_OUTPUT_ESCAPING.V1"
          ],
          "control_threat": "An attacker's script runs in another user's session and acts as that user.\n",
          "control_title": "Caller input is escaped before it reaches a browser",
          "finding_family_key": "src/pages/admin/MasterDataManagement.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "handleDeleteItem",
                  "kind": "function",
                  "name": "handleDeleteItem"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/pages/admin/MasterDataManagement.tsx"
                },
                "region": {
                  "endColumn": 7,
                  "endLine": 164,
                  "snippet": {
                    "text": "Swal.fire({\n      title: 'Delete master data item?',\n      html: `\u003cdiv style=\"text-align:left\"\u003eYou are about to permanently delete \u003cb\u003e${it?.name ?? 'this item'}\u003c/b\u003e.${childCount ? `\u003cbr/\u003e\u003cbr/\u003eThis item has \u003cb\u003e${childCount}\u003c/b\u003e child item(s) which may also be affected.` : ''}\u003cbr/\u003e\u003cbr/\u003eThis action cannot be undone.\u003c/div\u003e`,\n      icon: 'warning',\n      showCancelButton: true,\n      confirmButtonText: 'Yes, delete',\n      cancelButtonText: 'Cancel',\n      confirmButtonColor: 'hsl(0 84% 60%)',\n      focusCancel: true,\n    })"
                  },
                  "startColumn": 23,
                  "startLine": 155
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "b5ed399fa2e908facda1b592738720911e8f10ce052bb4c54972b6c3659556ce",
            "lovable/astImpact/v1": "7d890756833754644c04bc85b1a22136ccd25f7763fc22ed85d5c3ffde4d66d0",
            "lovable/astImpactContext/v1": "b5ed399fa2e908facda1b592738720911e8f10ce052bb4c54972b6c3659556ce",
            "lovable/astImpactSymbol/v1": "5bc5f2e6d8272e3c2be8cce249abae984d43501e5086f1b317be09ec91fbdc2e",
            "lovable/astLocation/v1": "3537829ef166ea98c937b19d2468518e94bfa3644d9b6cca0f46240b64ccc16a",
            "lovable/astOperation/v1": "75777c9b51c71657e9023928548b3041764871d919d569ecde9b8c122e23fb20",
            "lovable/astSymbol/v1": "5bc5f2e6d8272e3c2be8cce249abae984d43501e5086f1b317be09ec91fbdc2e",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "f6fef5e891f9abd35ee43908edddf4cb99840334cfed375463e7746a2cf2d85e",
            "lovable/logicalLocation/v1": "78cb96388e15c4abda03b78fb84118aa5e1d3ddb4f51c6a99bdb18a3d3990211",
            "lovable/primaryLocation/v1": "b80262d047bd3797a54729c2ec6eb76fd4f52db4acfca6a29cb1ef42e1cdb081",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "packet"
          },
          "projected_from_verdict": true,
          "subject": "MasterDataManagement item removal confirmation",
          "subject_kind": "object"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_26262cc297f1b1e7",
        "category": "abusable_endpoints",
        "name": "Connection testers can probe caller-configured destinations",
        "description": "The endpoint fetches a registered connection URL selected by the request.",
        "details": "Entry: supabase/functions/integration-test-connection/index.ts: the request supplies connection_id. Database policy integration_connections_write on public.integration_connections allows users with settings edit permission to write that row, including its base_url.\nOperation: fetch(conn.base_url, ...) sends the server-side probe request to the selected connection's configured URL.\nImpact: Blind GET to a caller-chosen public https host with redirect manual, fixed User-Agent, body drained and timeout capped; only ok/message/latency/http_status returned, so the effect is reachability probing of an external destination with the material precondition of settings-edit permission plus a writable base_url.\n\nLocation: supabase/functions/integration-test-connection/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:03:14.434020681Z",
        "metadata": {
          "attack_path": {
            "entry": "supabase/functions/integration-test-connection/index.ts: the request supplies connection_id. Database policy integration_connections_write on public.integration_connections allows users with settings edit permission to write that row, including its base_url.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/integration-test-connection/index.ts"
                  },
                  "region": {
                    "startColumn": 25,
                    "startLine": 19
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260804065012_08abb314-e1b4-4aa5-a533-1e5230fd16c5.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 89
                  }
                }
              }
            ],
            "impact": "Blind GET to a caller-chosen public https host with redirect manual, fixed User-Agent, body drained and timeout capped; only ok/message/latency/http_status returned, so the effect is reachability probing of an external destination with the material precondition of settings-edit permission plus a writable base_url.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/integration-test-connection/index.ts"
                  },
                  "region": {
                    "endColumn": 61,
                    "endLine": 51,
                    "snippet": {
                      "text": "message = conn.protocol === 'SMTP'\n        ? 'No endpoint configured — SMTP delivery is verified through the notification channel health console.'\n        : 'No endpoint URL configured for this connection.';"
                    },
                    "startColumn": 7,
                    "startLine": 49
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "fetch(conn.base_url, ...) sends the server-side probe request to the selected connection's configured URL.",
            "operation_kind": "assignment",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/integration-test-connection/index.ts"
                  },
                  "region": {
                    "endColumn": 60,
                    "endLine": 51,
                    "snippet": {
                      "text": "message = conn.protocol === 'SMTP'\n        ? 'No endpoint configured — SMTP delivery is verified through the notification channel health console.'\n        : 'No endpoint URL configured for this connection.'"
                    },
                    "startColumn": 7,
                    "startLine": 49
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Others can send messages or use service credits through your app",
          "control_id": "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1",
          "control_ids": [
            "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1"
          ],
          "control_threat": "A caller can send messages in the owner's name, use credits or incur usage charges on the owner's connected service accounts, or make the app send requests to destinations the caller chooses.\n",
          "control_title": "Outbound effects stay within what the requester may do",
          "finding_family_key": "supabase/functions/integration-test-connection/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/integration-test-connection/index.ts"
                },
                "region": {
                  "endColumn": 60,
                  "endLine": 51,
                  "snippet": {
                    "text": "message = conn.protocol === 'SMTP'\n        ? 'No endpoint configured — SMTP delivery is verified through the notification channel health console.'\n        : 'No endpoint URL configured for this connection.'"
                  },
                  "startColumn": 7,
                  "startLine": 49
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "56f69e6bbfec427a94865a6b7a8314a63b462574c472fb2ad40d751b5243051e",
            "lovable/astOperation/v1": "6e85e83799fb09a2033896a431ac8cdcc464d69d3d9c53de74452d801c53bea7",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "41786da4ede750aac5080459bad3dc9bc9ef1ae5760816a928a8f3ac0bfaef29",
            "lovable/previousFindingRecheck/v1": "lov_finding_26262cc297f1b1e7",
            "lovable/previousScanIdentity/v1": "lov_finding_26262cc297f1b1e7",
            "lovable/primaryLocation/v1": "7839976e8cbbf953092812e50734c612260caa9aec45b18443d0941f5de38f68",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/integration-test-connection/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "CLIENT_SIDE_AUTH",
        "internal_id": "lov_finding_2f6a4acecc492a72",
        "category": "access_control",
        "name": "Anyone with assessment editing access can approve AML reviews",
        "description": "Anyone with assessment editing access can mark risk reviews as approved and change their ratings, so oversight teams may rely on assessments that were never checked.",
        "details": "Entry: A signed-in user with aml_supervision edit permission can directly update public.aml_assessments; its write policy grants all write operations based on edit rather than the separate approve permission.\nOperation: Directly update status, approved_by, approved_at, and residual_rating on an AML assessment.\nImpact: Policy aml_assess_write grants ALL to aml_supervision.edit holders and authenticated has UPDATE; the separate aml_supervision.approve permission is seeded but no trigger, policy, or handler requires it, so an edit-only member durably writes status/approved_by/approved_at/residual_rating, which the Entity 360 AML tile then shows.\n\nLocation: public.aml_assessments",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T07:57:11.685790929Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in user with aml_supervision edit permission can directly update public.aml_assessments; its write policy grants all write operations based on edit rather than the separate approve permission.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260820113315_8f7a82d8-b328-4ea5-afe2-f97913e2621d.sql"
                  },
                  "region": {
                    "endLine": 175,
                    "startColumn": 1,
                    "startLine": 173
                  }
                }
              }
            ],
            "impact": "Policy aml_assess_write grants ALL to aml_supervision.edit holders and authenticated has UPDATE; the separate aml_supervision.approve permission is seeded but no trigger, policy, or handler requires it, so an edit-only member durably writes status/approved_by/approved_at/residual_rating, which the Entity 360 AML tile then shows.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260820113315_8f7a82d8-b328-4ea5-afe2-f97913e2621d.sql"
                  },
                  "region": {
                    "endLine": 120,
                    "startColumn": 1,
                    "startLine": 120
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/entity-detail/Entity360Overview.tsx"
                  },
                  "region": {
                    "endColumn": 81,
                    "endLine": 120,
                    "snippet": {
                      "text": "const residual = overview.aml.latest?.residual_rating as string | undefined;"
                    },
                    "startColumn": 5,
                    "startLine": 120
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Directly update status, approved_by, approved_at, and residual_rating on an AML assessment.",
            "operation_kind": "update",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260820113315_8f7a82d8-b328-4ea5-afe2-f97913e2621d.sql"
                  },
                  "region": {
                    "endLine": 120,
                    "startColumn": 1,
                    "startLine": 120
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Users can award themselves a role, money, or a win",
          "control_id": "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1",
          "control_ids": [
            "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1"
          ],
          "control_threat": "The caller supplies the answer and the server records it, so a user awards themselves privilege, money, or a win.\n",
          "control_title": "Decisions that grant value or privilege derive from server state",
          "finding_family_key": "supabase/migrations/20260820113315_8f7a82d8-b328-4ea5-afe2-f97913e2621d.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260820113315_8f7a82d8-b328-4ea5-afe2-f97913e2621d.sql"
                },
                "region": {
                  "endLine": 120,
                  "startColumn": 1,
                  "startLine": 120
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "42971d558c4e8e981d9f8b52cabd2f1fcd5ea62832ec6371ed314a180042c69a",
            "lovable/astImpactContext/v1": "9beb25bbada4860990b2f259cf672099cfea2f90fba4b3dff440d82c22bba9ce",
            "lovable/astImpactSymbol/v1": "6b8158fad325fd9263f576aa1d0bfd57004a716e405429c4533c82b3b9c598fe",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_2f6a4acecc492a72",
            "lovable/previousScanIdentity/v1": "lov_finding_2f6a4acecc492a72",
            "lovable/primaryLocation/v1": "288c3bdd403f83da963bfb81c75aba41f0a0421b910071674ef3f03fd45d9489",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "public.aml_assessments",
          "subject_kind": "object"
        }
      },
      {
        "id": "CLIENT_SIDE_AUTH",
        "internal_id": "lov_finding_315771a9c8459a2a",
        "category": "access_control",
        "name": "Staff with complaint viewing access can force escalations",
        "description": "Staff with complaint viewing access can place complaints in a chosen escalation tier, so fabricated cases can crowd the review queue and distract from genuine cases.",
        "details": "Entry: An authenticated user can call public.manual_escalate_complaint with a complaint ID, rule key, target tier, and severity; its permission guard accepts view_all without requiring triage or escalate.\nOperation: Insert a pending case using the caller-provided tier and severity without checking the caller has the escalate permission.\nImpact: The routine writes the caller-chosen case row plus audit log, and the complaint_escalation_cases BEFORE INSERT trigger calls escalation_raise, which durably inserts escalations, escalation_tier_events and notification events from the caller-supplied severity.\n\nLocation: public.complaint_escalation_cases",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:03:14.434020681Z",
        "metadata": {
          "attack_path": {
            "entry": "An authenticated user can call public.manual_escalate_complaint with a complaint ID, rule key, target tier, and severity; its permission guard accepts view_all without requiring triage or escalate.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260828163916_ed6cc839-64cc-4506-82e5-6f74ca28d7a2.sql"
                  },
                  "region": {
                    "endLine": 291,
                    "startColumn": 1,
                    "startLine": 254
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260717080933_5628bebf-1e99-4924-9335-02a1b340da89.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 238
                  }
                }
              }
            ],
            "impact": "The routine writes the caller-chosen case row plus audit log, and the complaint_escalation_cases BEFORE INSERT trigger calls escalation_raise, which durably inserts escalations, escalation_tier_events and notification events from the caller-supplied severity.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260828163916_ed6cc839-64cc-4506-82e5-6f74ca28d7a2.sql"
                  },
                  "region": {
                    "endLine": 291,
                    "startColumn": 1,
                    "startLine": 254
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Insert a pending case using the caller-provided tier and severity without checking the caller has the escalate permission.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260828163916_ed6cc839-64cc-4506-82e5-6f74ca28d7a2.sql"
                  },
                  "region": {
                    "endLine": 291,
                    "startColumn": 1,
                    "startLine": 254
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Users can award themselves a role, money, or a win",
          "control_id": "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1",
          "control_ids": [
            "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1"
          ],
          "control_threat": "The caller supplies the answer and the server records it, so a user awards themselves privilege, money, or a win.\n",
          "control_title": "Decisions that grant value or privilege derive from server state",
          "finding_family_key": "supabase/migrations/20260828163916_ed6cc839-64cc-4506-82e5-6f74ca28d7a2.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260828163916_ed6cc839-64cc-4506-82e5-6f74ca28d7a2.sql"
                },
                "region": {
                  "endLine": 291,
                  "startColumn": 1,
                  "startLine": 254
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_315771a9c8459a2a",
            "lovable/previousScanIdentity/v1": "lov_finding_315771a9c8459a2a",
            "lovable/primaryLocation/v1": "88365c381c536a1ef41b62c2412baa632bea9c6536877c3008fac375636e7d9e",
            "lovable/unconfirmedRescans/v1": "1",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "public.complaint_escalation_cases",
          "subject_kind": "object"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_36f7af1fedc15469",
        "category": "access_control",
        "name": "Someone with a correspondence link can keep access after removal",
        "description": "Someone with an old link can open a correspondence attachment for five minutes after thread access is removed, so confidential case communications remain exposed.",
        "details": "Entry: A user who can see a correspondence attachment can choose its download action; the storage policy checks staff status or current thread visibility when the link is created.\nOperation: Create a signed link for the correspondence file with a 300-second lifetime; its use does not re-evaluate thread visibility or staff status.\nImpact: createSignedUrl returns a 300-second URL for the correspondence bucket object after the storage policy is evaluated at issuance; the URL keeps returning the attachment from the durable bucket after the user loses thread visibility, and AttachmentsPanel opens it directly.\n\nLocation: correspondence attachment signed links",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "A user who can see a correspondence attachment can choose its download action; the storage policy checks staff status or current thread visibility when the link is created.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/correspondence/AttachmentsPanel.tsx"
                  },
                  "region": {
                    "startColumn": 58,
                    "startLine": 66
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260731093151_33600592-06ce-4e21-b609-57cf79044620.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 1
                  }
                }
              }
            ],
            "impact": "createSignedUrl returns a 300-second URL for the correspondence bucket object after the storage policy is evaluated at issuance; the URL keeps returning the attachment from the durable bucket after the user loses thread visibility, and AttachmentsPanel opens it directly.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/hooks/useCorrespondence.ts"
                  },
                  "region": {
                    "endColumn": 106,
                    "endLine": 626,
                    "snippet": {
                      "text": "supabase.storage.from('correspondence').createSignedUrl(storagePath, 300)"
                    },
                    "startColumn": 33,
                    "startLine": 626
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/correspondence/AttachmentsPanel.tsx"
                  },
                  "region": {
                    "endColumn": 46,
                    "endLine": 44,
                    "snippet": {
                      "text": "window.open(url, '_blank', 'noopener');"
                    },
                    "startColumn": 7,
                    "startLine": 44
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Create a signed link for the correspondence file with a 300-second lifetime; its use does not re-evaluate thread visibility or staff status.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/hooks/useCorrespondence.ts"
                  },
                  "region": {
                    "endColumn": 106,
                    "endLine": 626,
                    "snippet": {
                      "text": "supabase.storage.from('correspondence').createSignedUrl(storagePath, 300)"
                    },
                    "startColumn": 33,
                    "startLine": 626
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Removed collaborators keep their access",
          "control_id": "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1",
          "control_ids": [
            "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1"
          ],
          "control_threat": "A removed collaborator keeps access to the resource.\n",
          "control_title": "Removing access takes effect immediately",
          "finding_family_key": "src/components/correspondence/AttachmentsPanel.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "getCorrespondenceFileUrl",
                  "kind": "function",
                  "name": "getCorrespondenceFileUrl"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/hooks/useCorrespondence.ts"
                },
                "region": {
                  "endColumn": 106,
                  "endLine": 626,
                  "snippet": {
                    "text": "supabase.storage.from('correspondence').createSignedUrl(storagePath, 300)"
                  },
                  "startColumn": 33,
                  "startLine": 626
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "027c524cbc3bee79a5beb66ba1f7f98e5da87f0c921325f1605c9e5314491dd2",
            "lovable/astImpact/v1": "ae40ab1092af247840f14c3a06e93d493a08e8bd785c7cd78e0a291ff82136b6",
            "lovable/astImpactContext/v1": "0336cd87019bf5d6e57e9b4c4710379275d5b0a18118e01d442c323b89a3229d",
            "lovable/astImpactSymbol/v1": "7e13ddf0a240ebdc166da714369b403c2f8369af5177c0e4fcd570bb014a4ff6",
            "lovable/astLocation/v1": "28fffc2e1af237ba8757d0481d6105c437b92493ead97ee40595fdc7300b2f40",
            "lovable/astOperation/v1": "bdd5f1683c78c80b26934b3123a6ebebafcb445ccc89c68140cc0717fd047fc7",
            "lovable/astSymbol/v1": "18854b1a2d791c3fbf041357fc4e2911a1e9ea9328570423b6521eb367a05baa",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "e2acaaec7e06f749c0ca7f43b75f6fe586db6c4c4d1e490ac48f307cbb3d63ae",
            "lovable/logicalLocation/v1": "d34b22696404f58629fc86a7caadfc59f8ccacae75dbfe9e67d4c356b1bb006e",
            "lovable/primaryLocation/v1": "1e271e224714800bfa03920d1d05e1cf2f164b657027d4efefd5accf38cbcf12",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "correspondence attachment signed links",
          "subject_kind": "project"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_3d8d63c4b389789e",
        "category": "access_control",
        "name": "A deactivated committee member can still read committee votes",
        "description": "A committee member whose access is deactivated can still read every vote in their committee, so confidential fitness decisions stay visible after their access is removed.",
        "details": "Entry: The signed-in committee member requests vote rows in the fitness review screen; an administrator can revoke membership through public.fp_committee_member_set_active by setting is_active to false, but fp_committee_votes_read still checks only the user's committee-member row.\nOperation: The fitness review screen requests committee vote rows.\nImpact: Vote rows are gated by a stored server-side membership policy; fp_committee_member_set_active only flips is_active, which the SELECT policy never evaluates, so a deactivated member's session still reads vote, justification, weight and member identity rows.",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T12:07:29.410706032Z",
        "metadata": {
          "attack_path": {
            "entry": "The signed-in committee member requests vote rows in the fitness review screen; an administrator can revoke membership through public.fp_committee_member_set_active by setting is_active to false, but fp_committee_votes_read still checks only the user's committee-member row.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/fit-and-proper/FpDeterminationsPanel.tsx"
                  },
                  "region": {
                    "startColumn": 9,
                    "startLine": 217
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260820151329_6250f2e3-81ea-4c19-9e55-c28e45c21f75.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 299
                  }
                }
              }
            ],
            "impact": "Vote rows are gated by a stored server-side membership policy; fp_committee_member_set_active only flips is_active, which the SELECT policy never evaluates, so a deactivated member's session still reads vote, justification, weight and member identity rows.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/fit-and-proper/FpDeterminationsPanel.tsx"
                  },
                  "region": {
                    "endColumn": 107,
                    "endLine": 217,
                    "snippet": {
                      "text": "supabase.from('fp_committee_votes')\n        .select('id, member_id, vote, justification, voted_at, weight').eq('assessment_id', assessmentId!)"
                    },
                    "startColumn": 37,
                    "startLine": 216
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/fit-and-proper/FpDeterminationsPanel.tsx"
                  },
                  "region": {
                    "endColumn": 21,
                    "endLine": 484,
                    "snippet": {
                      "text": "(votes ?? []).map((v: any) =\u003e {\n                    const meta = VOTE_META[v.vote] || VOTE_META.abstain;\n                    const Icon = meta.icon;\n                    return (\n                      \u003cdiv key={v.id} className=\"flex items-start gap-2 text-sm border rounded p-2\"\u003e\n                        \u003cIcon className={`h-4 w-4 mt-0.5 ${meta.className}`} /\u003e\n                        \u003cdiv className=\"flex-1\"\u003e\n                          \u003cdiv\u003e\u003cstrong\u003e{v.profile?.full_name || 'Member'}\u003c/strong\u003e \u003cspan className=\"text-xs text-muted-foreground\"\u003e· {v.member?.member_role}\u003c/span\u003e\u003c/div\u003e\n                          {v.justification \u0026\u0026 \u003cdiv className=\"text-xs italic\"\u003e{v.justification}\u003c/div\u003e}\n                          \u003cdiv className=\"text-xs text-muted-foreground\"\u003e{new Date(v.voted_at).toLocaleString()}\u003c/div\u003e\n                        \u003c/div\u003e\n                      \u003c/div\u003e\n                    );\n                  })"
                    },
                    "startColumn": 20,
                    "startLine": 471
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "The fitness review screen requests committee vote rows.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/fit-and-proper/FpDeterminationsPanel.tsx"
                  },
                  "region": {
                    "endColumn": 107,
                    "endLine": 217,
                    "snippet": {
                      "text": "supabase.from('fp_committee_votes')\n        .select('id, member_id, vote, justification, voted_at, weight').eq('assessment_id', assessmentId!)"
                    },
                    "startColumn": 37,
                    "startLine": 216
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Removed collaborators keep their access",
          "control_id": "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1",
          "control_ids": [
            "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1"
          ],
          "control_threat": "A removed collaborator keeps access to the resource.\n",
          "control_title": "Removing access takes effect immediately",
          "finding_family_key": "src/components/fit-and-proper/FpDeterminationsPanel.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "queryFn",
                  "kind": "method",
                  "name": "queryFn"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/components/fit-and-proper/FpDeterminationsPanel.tsx"
                },
                "region": {
                  "endColumn": 107,
                  "endLine": 217,
                  "snippet": {
                    "text": "supabase.from('fp_committee_votes')\n        .select('id, member_id, vote, justification, voted_at, weight').eq('assessment_id', assessmentId!)"
                  },
                  "startColumn": 37,
                  "startLine": 216
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "1895fbf2289c45976c0924409187cf53aa10eb88d50a37b5632dd2571bfee58a",
            "lovable/astImpactContext/v1": "30c8764b06062deab1c280da3040597225c200353e22601be153320e926438f9",
            "lovable/astImpactSymbol/v1": "fb90555126d94a47fae03ac0767324d18a2bd76e16cc82251be50f26cf398ebd",
            "lovable/astLocation/v1": "b883623f0e661af14dd930f2c5e17ee526b32ad0fe82b187fc3c51856c251d4a",
            "lovable/astOperation/v1": "4b788c134a8d48e218b536e8984fb1fcdb83f07900d82f3457ed8553b6e55d10",
            "lovable/astSymbol/v1": "2e3172b7d4f652e62cb0d39c02cdd694fd09ccf0c62e1616bba0ef81eb6deb83",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "8afe722376f5060cee6564fbf5e0c3182e7ced7869635dea41d697f9702d14ba",
            "lovable/logicalLocation/v1": "b64cb1b4e543997afe69bc39083c29db7fbd0cfb442aaa0f57f7fb8be792a3c2",
            "lovable/previousFindingRecheck/v1": "lov_finding_3d8d63c4b389789e",
            "lovable/previousScanIdentity/v1": "lov_finding_3d8d63c4b389789e",
            "lovable/primaryLocation/v1": "8ca5c23bf7b48880bacdd1b79c474ce922d0875470e678abd7dd427811c1b604",
            "lovable/unconfirmedRescans/v1": "1",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "",
          "subject_kind": "project"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_41f974092555c406",
        "category": "abusable_endpoints",
        "name": "Workflow actors can override per-action notification content",
        "description": "A workflow actor can provide unbounded subject and body text for configured action notifications.",
        "details": "Entry: A signed-in caller with returns_management.workflow_action permission supplies notification_overrides; the handler maps the request text by binding_id.\nOperation: Dispatch a per-action notification using the selected configured recipient and caller-supplied subject and body overrides.\nImpact: dispatch-notification-event consumes request-supplied subject_override/body_override as emailSubject/emailBody (lines 1384-1392) and invokes send-notification with them (lines 1666-1671) for recipients resolved from the configured row, so request-written text is emailed to people other than the actor.\n\nLocation: supabase/functions/perform-return-workflow-action/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T10:41:48.368863101Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in caller with returns_management.workflow_action permission supplies notification_overrides; the handler maps the request text by binding_id.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/perform-return-workflow-action/index.ts"
                  },
                  "region": {
                    "startColumn": 9,
                    "startLine": 65
                  }
                }
              }
            ],
            "impact": "dispatch-notification-event consumes request-supplied subject_override/body_override as emailSubject/emailBody (lines 1384-1392) and invokes send-notification with them (lines 1666-1671) for recipients resolved from the configured row, so request-written text is emailed to people other than the actor.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/perform-return-workflow-action/index.ts"
                  },
                  "region": {
                    "endColumn": 15,
                    "endLine": 236,
                    "snippet": {
                      "text": "admin.functions.invoke(\"dispatch-notification-event\", {\n              body: {\n                event_key: (row as any).event_key,\n                entity_type: \"return\",\n                entity_id: return_id,\n                payload: {\n                  ...sharedPayload,\n                  action_notification_override: true,\n                  template_id: (row as any).template_id,\n                  recipient_type: (row as any).recipient_type,\n                  recipient_config: (row as any).recipient_config,\n                  binding_id: (row as any).id,\n                  subject_override: override?.subject,\n                  body_override: override?.body,\n                },\n              },\n            })"
                    },
                    "startColumn": 19,
                    "startLine": 220
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Dispatch a per-action notification using the selected configured recipient and caller-supplied subject and body overrides.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/perform-return-workflow-action/index.ts"
                  },
                  "region": {
                    "endColumn": 15,
                    "endLine": 236,
                    "snippet": {
                      "text": "admin.functions.invoke(\"dispatch-notification-event\", {\n              body: {\n                event_key: (row as any).event_key,\n                entity_type: \"return\",\n                entity_id: return_id,\n                payload: {\n                  ...sharedPayload,\n                  action_notification_override: true,\n                  template_id: (row as any).template_id,\n                  recipient_type: (row as any).recipient_type,\n                  recipient_config: (row as any).recipient_config,\n                  binding_id: (row as any).id,\n                  subject_override: override?.subject,\n                  body_override: override?.body,\n                },\n              },\n            })"
                    },
                    "startColumn": 19,
                    "startLine": 220
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Others can send messages or use service credits through your app",
          "control_id": "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1",
          "control_ids": [
            "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1"
          ],
          "control_threat": "A caller can send messages in the owner's name, use credits or incur usage charges on the owner's connected service accounts, or make the app send requests to destinations the caller chooses.\n",
          "control_title": "Outbound effects stay within what the requester may do",
          "finding_family_key": "supabase/functions/perform-return-workflow-action/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/perform-return-workflow-action/index.ts"
                },
                "region": {
                  "endColumn": 15,
                  "endLine": 236,
                  "snippet": {
                    "text": "admin.functions.invoke(\"dispatch-notification-event\", {\n              body: {\n                event_key: (row as any).event_key,\n                entity_type: \"return\",\n                entity_id: return_id,\n                payload: {\n                  ...sharedPayload,\n                  action_notification_override: true,\n                  template_id: (row as any).template_id,\n                  recipient_type: (row as any).recipient_type,\n                  recipient_config: (row as any).recipient_config,\n                  binding_id: (row as any).id,\n                  subject_override: override?.subject,\n                  body_override: override?.body,\n                },\n              },\n            })"
                  },
                  "startColumn": 19,
                  "startLine": 220
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "daf6d45ccd05e90be59a4c5bfe5b0ea1b6cca34da331dd39bbbe961ba822f56b",
            "lovable/astOperation/v1": "1d7912f890d33b6bb181913bc5097d4959649f30dbe72c67478f6ed674a08db9",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "56b83bdbabae66c5a04b20b43f24a239276c185fa17935e15b4419b3040c3581",
            "lovable/previousFindingRecheck/v1": "lov_finding_41f974092555c406",
            "lovable/previousScanIdentity/v1": "lov_finding_41f974092555c406",
            "lovable/primaryLocation/v1": "9dfe2aaa9faa1c0f037d10c39eeab706caf7f374e3799a25e38c59aa4bbd3290",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/perform-return-workflow-action/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_42250eda7080cff9_514643b6",
        "category": "abusable_endpoints",
        "name": "Anyone can send verification emails to any address",
        "description": "Anyone can make your app send a branded verification code email to any address they choose, so strangers can receive unsolicited messages in your organisation's name.",
        "details": "Entry: The public handler takes email and purpose from the request body. It verifies a session and replaces the address only for login_2fa; for enable_2fa and disable_2fa the caller's supplied email remains the destination.\nOperation: Send a transactional OTP email to the request-selected email address.\nImpact: The request-supplied email reaches sendEmailWithFallback, which performs a real POST to api.resend.com (or an SMTP send); the message leaves the app to a mailbox the caller picked, with no sign-in on the registration and 2FA purpose paths.\n\nLocation: supabase/functions/send-registration-otp/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "The public handler takes email and purpose from the request body. It verifies a session and replaces the address only for login_2fa; for enable_2fa and disable_2fa the caller's supplied email remains the destination.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 11,
                    "startLine": 42
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 17,
                    "startLine": 43
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 9,
                    "startLine": 47
                  }
                }
              }
            ],
            "impact": "The request-supplied email reaches sendEmailWithFallback, which performs a real POST to api.resend.com (or an SMTP send); the message leaves the app to a mailbox the caller picked, with no sign-in on the registration and 2FA purpose paths.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 11,
                    "endLine": 178,
                    "snippet": {
                      "text": "sendEmailWithFallback(emailConfig, {\n          to: email,\n          subject,\n          text,\n          html,\n          origin: otpOrigin,\n        })"
                    },
                    "startColumn": 34,
                    "startLine": 172
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Send a transactional OTP email to the request-selected email address.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 11,
                    "endLine": 178,
                    "snippet": {
                      "text": "sendEmailWithFallback(emailConfig, {\n          to: email,\n          subject,\n          text,\n          html,\n          origin: otpOrigin,\n        })"
                    },
                    "startColumn": 34,
                    "startLine": 172
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Others can send messages or use service credits through your app",
          "control_id": "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1",
          "control_ids": [
            "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1"
          ],
          "control_threat": "A caller can send messages in the owner's name, use credits or incur usage charges on the owner's connected service accounts, or make the app send requests to destinations the caller chooses.\n",
          "control_title": "Outbound effects stay within what the requester may do",
          "finding_family_key": "supabase/functions/send-registration-otp/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/send-registration-otp/index.ts"
                },
                "region": {
                  "endColumn": 11,
                  "endLine": 178,
                  "snippet": {
                    "text": "sendEmailWithFallback(emailConfig, {\n          to: email,\n          subject,\n          text,\n          html,\n          origin: otpOrigin,\n        })"
                  },
                  "startColumn": 34,
                  "startLine": 172
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "49f9a501022c79648e550da6641ed2bc9ee909ad523ac63ce634c4240c043380",
            "lovable/astOperation/v1": "846418d036d70e16173ff3f22ed3b247334ccdc00346f0955646b51a43f0436b",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "f1b1ca24b8795b7a238472851cb8b0ea5501118fafbb0be8ef53523c87466613",
            "lovable/primaryLocation/v1": "f4e0d0fafa2a3a350df268212696047e22b10d61a2528cfda0c908acad65e328",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/send-registration-otp/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_42250eda7080cff9_b04ab939",
        "category": "abusable_endpoints",
        "name": "Anyone can learn when an address hit the code limit",
        "description": "Anyone can learn when an address has hit the code limit, so applicants' verification activity is exposed.",
        "details": "Entry: Anyone can submit an email address for a registration code; the request uses that address for a private OTP-history count without requiring a signed-in session.\nOperation: When the private count reaches the threshold, the action returns a distinct response revealing the address's recent verification-code activity.\nImpact: The login_2fa path verifies the caller's bearer token via auth.getClaims and rejects callers without a session binding before touching otp_verifications; the default registration branch performs the same private count for a caller-named address and discloses the over-limit branch, bypassing that credential gate.\n\nLocation: supabase/functions/send-registration-otp/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T07:57:11.685790929Z",
        "metadata": {
          "attack_path": {
            "entry": "Anyone can submit an email address for a registration code; the request uses that address for a private OTP-history count without requiring a signed-in session.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 11,
                    "startLine": 42
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 9,
                    "startLine": 43
                  }
                }
              }
            ],
            "impact": "The login_2fa path verifies the caller's bearer token via auth.getClaims and rejects callers without a session binding before touching otp_verifications; the default registration branch performs the same private count for a caller-named address and discloses the over-limit branch, bypassing that credential gate.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 122,
                    "endLine": 56,
                    "snippet": {
                      "text": "const { data: claimsData, error: claimsErr } = await authClient.auth.getClaims(authHeader.slice(\"Bearer \".length));"
                    },
                    "startColumn": 7,
                    "startLine": 56
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 43,
                    "endLine": 58,
                    "snippet": {
                      "text": "if (!binding) return unauthorized();"
                    },
                    "startColumn": 7,
                    "startLine": 58
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 38,
                    "endLine": 77,
                    "snippet": {
                      "text": "const { count } = await supabaseAdmin\n      .from(\"otp_verifications\")\n      .select(\"id\", { count: \"exact\", head: true })\n      .eq(\"user_email\", email)\n      .eq(\"channel\", channel)\n      .eq(\"purpose\", purpose)\n      .gte(\"created_at\", oneHourAgo);"
                    },
                    "startColumn": 5,
                    "startLine": 71
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "When the private count reaches the threshold, the action returns a distinct response revealing the address's recent verification-code activity.",
            "operation_kind": "return",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 86,
                    "snippet": {
                      "text": "return new Response(\n        JSON.stringify({ error: \"Too many OTP requests. Please try again later.\" }),\n        {\n          status: 200,\n          headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n        }\n      );"
                    },
                    "startColumn": 7,
                    "startLine": 80
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Private data can be read without checking who is asking",
          "control_id": "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1",
          "control_ids": [
            "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1"
          ],
          "control_threat": "An anonymous caller reads or changes another user's data through a handler.\n",
          "control_title": "Server handlers touching private data verify the caller",
          "finding_family_key": "supabase/functions/send-registration-otp/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/send-registration-otp/index.ts"
                },
                "region": {
                  "endColumn": 9,
                  "endLine": 86,
                  "snippet": {
                    "text": "return new Response(\n        JSON.stringify({ error: \"Too many OTP requests. Please try again later.\" }),\n        {\n          status: 200,\n          headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n        }\n      );"
                  },
                  "startColumn": 7,
                  "startLine": 80
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "172b74feca388ecf356efcd671b84a7d806adfcc34337f9b1278d3fc343432e9",
            "lovable/astOperation/v1": "03d9c436b121b0b8a95e9e92d7c885e0c062515ffb63108c8873d57c7c4077fa",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "bc46459f8c65d33b613cb85c40dca81e84db90b0b18e74865e5217f0b1c96d1f",
            "lovable/previousFindingRecheck/v1": "lov_finding_088fb39262bb3469",
            "lovable/primaryLocation/v1": "bc22f320240dc8102ab00b511eca3d610603c200d821c0c9b8e22c70dedbf0ca",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/send-registration-otp/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_42250eda7080cff9_c483593b",
        "category": "abusable_endpoints",
        "name": "Anyone can learn when an address hit the code limit",
        "description": "Anyone can learn when an address has hit the code limit, so applicants' verification activity is exposed.",
        "details": "Entry: Anyone can submit an email address for a registration code; the request uses that address for a private OTP-history count without requiring a signed-in session.\nOperation: When the private count reaches the threshold, the action returns a distinct response revealing the address's recent verification-code activity.\nImpact: The service-role count over otp_verifications (71-77) drives a distinct over-limit response (79-86), letting an unauthenticated caller test any enumerable address for pending verification activity; bounded by the per-address threshold precondition.\n\nLocation: supabase/functions/send-registration-otp/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "Anyone can submit an email address for a registration code; the request uses that address for a private OTP-history count without requiring a signed-in session.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 11,
                    "startLine": 42
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 9,
                    "startLine": 43
                  }
                }
              }
            ],
            "impact": "The service-role count over otp_verifications (71-77) drives a distinct over-limit response (79-86), letting an unauthenticated caller test any enumerable address for pending verification activity; bounded by the per-address threshold precondition.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 86,
                    "snippet": {
                      "text": "return new Response(\n        JSON.stringify({ error: \"Too many OTP requests. Please try again later.\" }),\n        {\n          status: 200,\n          headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n        }\n      );"
                    },
                    "startColumn": 7,
                    "startLine": 80
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "When the private count reaches the threshold, the action returns a distinct response revealing the address's recent verification-code activity.",
            "operation_kind": "return",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 86,
                    "snippet": {
                      "text": "return new Response(\n        JSON.stringify({ error: \"Too many OTP requests. Please try again later.\" }),\n        {\n          status: 200,\n          headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n        }\n      );"
                    },
                    "startColumn": 7,
                    "startLine": 80
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Private data can be read without checking who is asking",
          "control_id": "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1",
          "control_ids": [
            "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1"
          ],
          "control_threat": "An anonymous caller reads or changes another user's data through a handler.\n",
          "control_title": "Server handlers touching private data verify the caller",
          "finding_family_key": "supabase/functions/send-registration-otp/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/send-registration-otp/index.ts"
                },
                "region": {
                  "endColumn": 9,
                  "endLine": 86,
                  "snippet": {
                    "text": "return new Response(\n        JSON.stringify({ error: \"Too many OTP requests. Please try again later.\" }),\n        {\n          status: 200,\n          headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n        }\n      );"
                  },
                  "startColumn": 7,
                  "startLine": 80
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "172b74feca388ecf356efcd671b84a7d806adfcc34337f9b1278d3fc343432e9",
            "lovable/astOperation/v1": "03d9c436b121b0b8a95e9e92d7c885e0c062515ffb63108c8873d57c7c4077fa",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "bc46459f8c65d33b613cb85c40dca81e84db90b0b18e74865e5217f0b1c96d1f",
            "lovable/previousFindingRecheck/v1": "lov_finding_088fb39262bb3469",
            "lovable/primaryLocation/v1": "bc22f320240dc8102ab00b511eca3d610603c200d821c0c9b8e22c70dedbf0ca",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/send-registration-otp/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_42250eda7080cff9_dfcd212c",
        "category": "abusable_endpoints",
        "name": "Anyone can request codes for another person’s email",
        "description": "Anyone can make your app send repeated verification messages to another person’s inbox, so users can be spammed and lose trust.",
        "details": "Entry: An internet visitor submits an email and uses the public registration-code path, which takes the recipient directly from the request without checking a user or provider credential.\nOperation: Store a new verification-code record for the request-supplied email and registration purpose.\nImpact: Service-role insert of a verification row for the caller-named address (94-102) plus a real Resend/SMTP send to that mailbox (172-178, email-provider.ts 296-361) — a durable write and an outbound message.\n\nLocation: supabase/functions/send-registration-otp/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "An internet visitor submits an email and uses the public registration-code path, which takes the recipient directly from the request without checking a user or provider credential.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 24,
                    "startLine": 41
                  }
                }
              }
            ],
            "impact": "Service-role insert of a verification row for the caller-named address (94-102) plus a real Resend/SMTP send to that mailbox (172-178, email-provider.ts 296-361) — a durable write and an outbound message.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 10,
                    "endLine": 102,
                    "snippet": {
                      "text": "const { error: insertError } = await supabaseAdmin\n      .from(\"otp_verifications\")\n      .insert({\n        user_email: email,\n        channel,\n          purpose,\n        code_hash: codeHash,\n        expires_at: expiresAt,\n      });"
                    },
                    "startColumn": 5,
                    "startLine": 94
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 11,
                    "endLine": 178,
                    "snippet": {
                      "text": "sendEmailWithFallback(emailConfig, {\n          to: email,\n          subject,\n          text,\n          html,\n          origin: otpOrigin,\n        })"
                    },
                    "startColumn": 34,
                    "startLine": 172
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Store a new verification-code record for the request-supplied email and registration purpose.",
            "operation_kind": "assignment",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 10,
                    "endLine": 102,
                    "snippet": {
                      "text": "const { error: insertError } = await supabaseAdmin\n      .from(\"otp_verifications\")\n      .insert({\n        user_email: email,\n        channel,\n          purpose,\n        code_hash: codeHash,\n        expires_at: expiresAt,\n      });"
                    },
                    "startColumn": 5,
                    "startLine": 94
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Private data can be read without checking who is asking",
          "control_id": "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1",
          "control_ids": [
            "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1"
          ],
          "control_threat": "An anonymous caller reads or changes another user's data through a handler.\n",
          "control_title": "Server handlers touching private data verify the caller",
          "finding_family_key": "supabase/functions/send-registration-otp/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/send-registration-otp/index.ts"
                },
                "region": {
                  "endColumn": 10,
                  "endLine": 102,
                  "snippet": {
                    "text": "const { error: insertError } = await supabaseAdmin\n      .from(\"otp_verifications\")\n      .insert({\n        user_email: email,\n        channel,\n          purpose,\n        code_hash: codeHash,\n        expires_at: expiresAt,\n      });"
                  },
                  "startColumn": 5,
                  "startLine": 94
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "49f9a501022c79648e550da6641ed2bc9ee909ad523ac63ce634c4240c043380",
            "lovable/astOperation/v1": "9ca5aa775131e4696602818e0b891cd57da4577026c9aa9a1dc73ba08b660bbe",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "57512bb719c9851f1bd3da18c15b3f5fd08e90db035f659b573b03062162bbd4",
            "lovable/primaryLocation/v1": "84f05071c51ef65851508ad95a2312dfbde3f0a15c28ab0aca0a875e024c60dc",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/send-registration-otp/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_42250eda7080cff9_f14ec970",
        "category": "abusable_endpoints",
        "name": "Anyone can send verification emails to other people",
        "description": "Anyone can send verification emails to any address in your app's name, so recipients can receive unsolicited messages.",
        "details": "Entry: A visitor chooses an address and an arbitrary verification purpose in the public request; only the sign-in-code purpose replaces the address with the signed-in user's own.\nOperation: Send an email verification code to the request-selected recipient.\nImpact: sendEmailWithFallback performs a real Resend POST or SMTP send (email-provider.ts 296-361) to the request-supplied address, so a message leaves the system to a mailbox the caller picked.\n\nLocation: send-registration-otp",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "A visitor chooses an address and an arbitrary verification purpose in the public request; only the sign-in-code purpose replaces the address with the signed-in user's own.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 41
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 42
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 43
                  }
                }
              }
            ],
            "impact": "sendEmailWithFallback performs a real Resend POST or SMTP send (email-provider.ts 296-361) to the request-supplied address, so a message leaves the system to a mailbox the caller picked.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 11,
                    "endLine": 178,
                    "snippet": {
                      "text": "sendEmailWithFallback(emailConfig, {\n          to: email,\n          subject,\n          text,\n          html,\n          origin: otpOrigin,\n        })"
                    },
                    "startColumn": 34,
                    "startLine": 172
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Send an email verification code to the request-selected recipient.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 11,
                    "endLine": 178,
                    "snippet": {
                      "text": "sendEmailWithFallback(emailConfig, {\n          to: email,\n          subject,\n          text,\n          html,\n          origin: otpOrigin,\n        })"
                    },
                    "startColumn": 34,
                    "startLine": 172
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Others can send messages or use service credits through your app",
          "control_id": "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1",
          "control_ids": [
            "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1"
          ],
          "control_threat": "A caller can send messages in the owner's name, use credits or incur usage charges on the owner's connected service accounts, or make the app send requests to destinations the caller chooses.\n",
          "control_title": "Outbound effects stay within what the requester may do",
          "finding_family_key": "supabase/functions/send-registration-otp/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/send-registration-otp/index.ts"
                },
                "region": {
                  "endColumn": 11,
                  "endLine": 178,
                  "snippet": {
                    "text": "sendEmailWithFallback(emailConfig, {\n          to: email,\n          subject,\n          text,\n          html,\n          origin: otpOrigin,\n        })"
                  },
                  "startColumn": 34,
                  "startLine": 172
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "49f9a501022c79648e550da6641ed2bc9ee909ad523ac63ce634c4240c043380",
            "lovable/astOperation/v1": "846418d036d70e16173ff3f22ed3b247334ccdc00346f0955646b51a43f0436b",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "f1b1ca24b8795b7a238472851cb8b0ea5501118fafbb0be8ef53523c87466613",
            "lovable/previousFindingRecheck/v1": "lov_finding_d146114b91ad99ab",
            "lovable/primaryLocation/v1": "f4e0d0fafa2a3a350df268212696047e22b10d61a2528cfda0c908acad65e328",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "send-registration-otp",
          "subject_kind": "function"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_42eda3f3ef76c042",
        "category": "abusable_endpoints",
        "name": "Anyone who can manage users can send credentials to any mailbox",
        "description": "Anyone who can manage users can send a new account's temporary password to a mailbox they choose, so sign-in details can reach the wrong person.",
        "details": "Entry: A signed-in user with user-creation permission supplies the new account email, password, and `send_email`; the function passes that email and password to its internal mail-delivery function.\nOperation: POST the credentials email to the configured email provider\nImpact: Same existing issue: the request-supplied email is handed to sendEmailWithFallback, and sendViaResend posts to Resend with to:[input.to] and a body containing the request-written temporary password; no recipient bound exists beyond QA-address suppression.\n\nLocation: create-web-user",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:03:14.434020681Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in user with user-creation permission supplies the new account email, password, and `send_email`; the function passes that email and password to its internal mail-delivery function.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/create-web-user/index.ts"
                  },
                  "region": {
                    "startColumn": 13,
                    "startLine": 37
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/create-web-user/index.ts"
                  },
                  "region": {
                    "startColumn": 19,
                    "startLine": 423
                  }
                }
              }
            ],
            "impact": "Same existing issue: the request-supplied email is handed to sendEmailWithFallback, and sendViaResend posts to Resend with to:[input.to] and a body containing the request-written temporary password; no recipient bound exists beyond QA-address suppression.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/_shared/email-provider.ts"
                  },
                  "region": {
                    "endColumn": 7,
                    "endLine": 212,
                    "snippet": {
                      "text": "fetch(\"https://api.resend.com/emails\", {\n      method: \"POST\",\n      headers: {\n        Authorization: `Bearer ${cfg.resend.apiKey}`,\n        \"Content-Type\": \"application/json\",\n      },\n      body: JSON.stringify({\n        from: `${fromName} \u003c${fromEmail}\u003e`,\n        to: [input.to],\n        subject: input.subject,\n        text: input.text || undefined,\n        html: input.html || undefined,\n        reply_to: input.replyTo || cfg.general.replyTo || undefined,\n      }),\n      signal: controller.signal,\n    })"
                    },
                    "startColumn": 23,
                    "startLine": 197
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "POST the credentials email to the configured email provider",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/_shared/email-provider.ts"
                  },
                  "region": {
                    "endColumn": 7,
                    "endLine": 212,
                    "snippet": {
                      "text": "fetch(\"https://api.resend.com/emails\", {\n      method: \"POST\",\n      headers: {\n        Authorization: `Bearer ${cfg.resend.apiKey}`,\n        \"Content-Type\": \"application/json\",\n      },\n      body: JSON.stringify({\n        from: `${fromName} \u003c${fromEmail}\u003e`,\n        to: [input.to],\n        subject: input.subject,\n        text: input.text || undefined,\n        html: input.html || undefined,\n        reply_to: input.replyTo || cfg.general.replyTo || undefined,\n      }),\n      signal: controller.signal,\n    })"
                    },
                    "startColumn": 23,
                    "startLine": 197
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Others can send messages or use service credits through your app",
          "control_id": "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1",
          "control_ids": [
            "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1"
          ],
          "control_threat": "A caller can send messages in the owner's name, use credits or incur usage charges on the owner's connected service accounts, or make the app send requests to destinations the caller chooses.\n",
          "control_title": "Outbound effects stay within what the requester may do",
          "finding_family_key": "supabase/functions/create-web-user/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "sendViaResend",
                  "kind": "function",
                  "name": "sendViaResend"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/_shared/email-provider.ts"
                },
                "region": {
                  "endColumn": 7,
                  "endLine": 212,
                  "snippet": {
                    "text": "fetch(\"https://api.resend.com/emails\", {\n      method: \"POST\",\n      headers: {\n        Authorization: `Bearer ${cfg.resend.apiKey}`,\n        \"Content-Type\": \"application/json\",\n      },\n      body: JSON.stringify({\n        from: `${fromName} \u003c${fromEmail}\u003e`,\n        to: [input.to],\n        subject: input.subject,\n        text: input.text || undefined,\n        html: input.html || undefined,\n        reply_to: input.replyTo || cfg.general.replyTo || undefined,\n      }),\n      signal: controller.signal,\n    })"
                  },
                  "startColumn": 23,
                  "startLine": 197
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "10c51a58d80a2169e8c821474a04f42f71694548addbe4a19edbaac034d5f6a2",
            "lovable/astImpact/v1": "694270ae67608f0a3dfdd2494f115b027a7775f8db9330fb7488c18a7a19e49e",
            "lovable/astImpactContext/v1": "10c51a58d80a2169e8c821474a04f42f71694548addbe4a19edbaac034d5f6a2",
            "lovable/astImpactSymbol/v1": "5e04d7b6889eda2e4d8836e99667846217e1737972deb52edaffa16fd0690600",
            "lovable/astLocation/v1": "0a132c2b54ef637b03a9fb12e15ef37502ab9a9ad36b40d79defd0b937481d84",
            "lovable/astOperation/v1": "3c52a4313a8cbf1161c44e4a262d1c52480881c0ecb20d4d126273d5c089922b",
            "lovable/astSymbol/v1": "5e04d7b6889eda2e4d8836e99667846217e1737972deb52edaffa16fd0690600",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "b8cf30215e6235fabde1def032a4064d4b063456e15f1021666d07545421770b",
            "lovable/logicalLocation/v1": "bc4f4d11047ff7786ed4a364107cefd6afcde45fe45771db0cb55bbcab7035be",
            "lovable/previousFindingRecheck/v1": "lov_finding_42eda3f3ef76c042",
            "lovable/previousScanIdentity/v1": "lov_finding_42eda3f3ef76c042",
            "lovable/primaryLocation/v1": "1ffa70a6188b13e1db10ee82a2c2c26a1fd816d28e3e7cc828cdb2d9d386bcfa",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "create-web-user",
          "subject_kind": "function"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_47758f002205120c",
        "category": "abusable_endpoints",
        "name": "Any settings manager can send screening data to any site",
        "description": "Any user with settings and screening access can send people's identity details to a destination they choose, so sensitive personal information can be exposed.",
        "details": "Entry: A user with settings.edit can replace the screening connection's destination, then submit an assessment they may read for a screening run; the active screening connection is enabled by the repository configuration.\nOperation: Send the screening request to the destination loaded from the editable connection record.\nImpact: fp-screening-run builds the sanctions/PEP payload from fp_individuals (name, date of birth, nationality) and executeConnector POSTs it to the integration_connections.base_url row a settings editor wrote. integration_connection_save only enforces an https:// regex and the connector runtime applies no destination guard, so the body reaches a caller-chosen external site.\n\nLocation: fp-screening-run",
        "level": "error",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T07:57:11.685790929Z",
        "metadata": {
          "attack_path": {
            "entry": "A user with settings.edit can replace the screening connection's destination, then submit an assessment they may read for a screening run; the active screening connection is enabled by the repository configuration.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/baseline/82_policies.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 653
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/fp-screening-run/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 92
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260806063732_7fadfe56-0841-42f1-b758-f6aac4d193e0.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 20
                  }
                }
              }
            ],
            "impact": "fp-screening-run builds the sanctions/PEP payload from fp_individuals (name, date of birth, nationality) and executeConnector POSTs it to the integration_connections.base_url row a settings editor wrote. integration_connection_save only enforces an https:// regex and the connector runtime applies no destination guard, so the body reaches a caller-chosen external site.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/_shared/connector/runtime.ts"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 279,
                    "snippet": {
                      "text": "fetch(url, {\n        method: req.method,\n        headers,\n        body: payload,\n        signal: controller.signal,\n        redirect: 'manual',\n      })"
                    },
                    "startColumn": 25,
                    "startLine": 273
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/_shared/fp/screeningProvider.ts"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 382,
                    "snippet": {
                      "text": "return {\n        integrationKey: 'sanctions_screening',\n        operation: 'screen',\n        payload: {\n          name: person.full_name,\n          subjectType: 'individual',\n          dateOfBirth: person.date_of_birth ?? null,\n          country: person.nationality ?? null,\n          lists: ['UN', 'OFAC', 'EU', 'UK_HMT'],\n          threshold: 0.85,\n          reference,\n        },\n      };"
                    },
                    "startColumn": 7,
                    "startLine": 370
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Send the screening request to the destination loaded from the editable connection record.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/_shared/connector/runtime.ts"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 279,
                    "snippet": {
                      "text": "fetch(url, {\n        method: req.method,\n        headers,\n        body: payload,\n        signal: controller.signal,\n        redirect: 'manual',\n      })"
                    },
                    "startColumn": 25,
                    "startLine": 273
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Others can send messages or use service credits through your app",
          "control_id": "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1",
          "control_ids": [
            "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1"
          ],
          "control_threat": "A caller can send messages in the owner's name, use credits or incur usage charges on the owner's connected service accounts, or make the app send requests to destinations the caller chooses.\n",
          "control_title": "Outbound effects stay within what the requester may do",
          "finding_family_key": "supabase/baseline/82_policies.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "executeConnector",
                  "kind": "function",
                  "name": "executeConnector"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/_shared/connector/runtime.ts"
                },
                "region": {
                  "endColumn": 9,
                  "endLine": 279,
                  "snippet": {
                    "text": "fetch(url, {\n        method: req.method,\n        headers,\n        body: payload,\n        signal: controller.signal,\n        redirect: 'manual',\n      })"
                  },
                  "startColumn": 25,
                  "startLine": 273
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "363825ac8434a34799a17dc020ab7e4fb5b7bdcd1817377c5e2a4aa08d8dd7c4",
            "lovable/astLocation/v1": "d21921a3e6cbe8d778b8bb5bb7fe1051da85482749785b2f137f73b34ec87240",
            "lovable/astOperation/v1": "dd97a010c7fd0ce5b9829d9d8992bc53b3800c611c3e8ee559ff16e6b34c7a98",
            "lovable/astSymbol/v1": "5f3d75d3d680b8c5941589ad3ee2aeab4d4b8b23ec9f843d4d175d19363c4924",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "6dca7646d5ecce7b7ec68cffd246ed15c287de73c51cad5afa5716afadaac53a",
            "lovable/logicalLocation/v1": "b09846e4b2db649cf9912f9898e8b0d502a50b4a218464e38821775904fa95bc",
            "lovable/primaryLocation/v1": "c57dc6809f02bdf0e8239c8aa0d82c9051f592c4155f3d44e1f90360f065fb6c",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "fp-screening-run",
          "subject_kind": "function"
        }
      },
      {
        "id": "INPUT_VALIDATION",
        "internal_id": "lov_finding_49dd2755547f41e9",
        "category": "unsafe_input",
        "name": "Any entity user can run code through staff account removal",
        "description": "Any entity user can run code in a staff member’s browser through account removal, so their signed-in session and records can be exposed or changed.",
        "details": "Entry: An entity user changes their own display name in the profile screen; the saved profile is returned in the entity user list staff can manage.\nOperation: SweetAlert displays the account-removal confirmation using the selected user's unescaped name as HTML.\nImpact: The user's full_name is written durably by the account holder themselves via handleSaveProfile (Profile.tsx:119) and is interpolated unescaped into Swal.fire html at WebUsersTab.tsx:261, so a crafted name executes script in the staff member's authenticated browser session when they confirm deletion.\n\nLocation: WebUsersTab account-removal confirmation",
        "level": "error",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "An entity user changes their own display name in the profile screen; the saved profile is returned in the entity user list staff can manage.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/Profile.tsx"
                  },
                  "region": {
                    "endColumn": 120,
                    "endLine": 288,
                    "startColumn": 1,
                    "startLine": 288
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/Profile.tsx"
                  },
                  "region": {
                    "endColumn": 31,
                    "endLine": 119,
                    "startColumn": 9,
                    "startLine": 119
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/entity-detail/WebUsersTab.tsx"
                  },
                  "region": {
                    "endColumn": 18,
                    "endLine": 74,
                    "startColumn": 5,
                    "startLine": 74
                  }
                }
              }
            ],
            "impact": "The user's full_name is written durably by the account holder themselves via handleSaveProfile (Profile.tsx:119) and is interpolated unescaped into Swal.fire html at WebUsersTab.tsx:261, so a crafted name executes script in the staff member's authenticated browser session when they confirm deletion.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/entity-detail/WebUsersTab.tsx"
                  },
                  "region": {
                    "endColumn": 7,
                    "endLine": 266,
                    "snippet": {
                      "text": "Swal.fire({\n      title: 'Delete user?',\n      html: `This permanently removes \u003cb\u003e${u.full_name || u.email}\u003c/b\u003e and revokes their access. This cannot be undone.`,\n      icon: 'error',\n      showCancelButton: true,\n      confirmButtonText: 'Yes, delete',\n      confirmButtonColor: '#dc2626',\n    })"
                    },
                    "startColumn": 26,
                    "startLine": 259
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "SweetAlert displays the account-removal confirmation using the selected user's unescaped name as HTML.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/entity-detail/WebUsersTab.tsx"
                  },
                  "region": {
                    "endColumn": 7,
                    "endLine": 266,
                    "snippet": {
                      "text": "Swal.fire({\n      title: 'Delete user?',\n      html: `This permanently removes \u003cb\u003e${u.full_name || u.email}\u003c/b\u003e and revokes their access. This cannot be undone.`,\n      icon: 'error',\n      showCancelButton: true,\n      confirmButtonText: 'Yes, delete',\n      confirmButtonColor: '#dc2626',\n    })"
                    },
                    "startColumn": 26,
                    "startLine": 259
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Submitted text can run as a script in other users' browsers",
          "control_id": "LOV.IN.BROWSER_OUTPUT_ESCAPING.V1",
          "control_ids": [
            "LOV.IN.BROWSER_OUTPUT_ESCAPING.V1"
          ],
          "control_threat": "An attacker's script runs in another user's session and acts as that user.\n",
          "control_title": "Caller input is escaped before it reaches a browser",
          "finding_family_key": "src/pages/Profile.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "deleteUser",
                  "kind": "function",
                  "name": "deleteUser"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/components/entity-detail/WebUsersTab.tsx"
                },
                "region": {
                  "endColumn": 7,
                  "endLine": 266,
                  "snippet": {
                    "text": "Swal.fire({\n      title: 'Delete user?',\n      html: `This permanently removes \u003cb\u003e${u.full_name || u.email}\u003c/b\u003e and revokes their access. This cannot be undone.`,\n      icon: 'error',\n      showCancelButton: true,\n      confirmButtonText: 'Yes, delete',\n      confirmButtonColor: '#dc2626',\n    })"
                  },
                  "startColumn": 26,
                  "startLine": 259
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "b8bca0331d64d27be7b833e4e7a49551180e6dd38dd2150b2ed430026941983f",
            "lovable/astImpact/v1": "e576f47fb3b025fe723ffbce77b409ba7f81e0fe50f212a006ac06d7bc908b23",
            "lovable/astImpactContext/v1": "b8bca0331d64d27be7b833e4e7a49551180e6dd38dd2150b2ed430026941983f",
            "lovable/astImpactSymbol/v1": "f4565403175d4e863e8635b05e213ae33e3fd61e606718c20b167d1b5f9882bf",
            "lovable/astLocation/v1": "9f757079f95fbb6587c554fb73bab1dfb41c9857bcdf10df062aa517b45ae301",
            "lovable/astOperation/v1": "2e261a57b797763dca6c97e771c0dc7241f0a5632c9dcbfd3fa7a3a6acda5a21",
            "lovable/astSymbol/v1": "f4565403175d4e863e8635b05e213ae33e3fd61e606718c20b167d1b5f9882bf",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "e0a07fc3d65167fa98b11dc956af3abe4a5aee56bf551b107a770063934d6e35",
            "lovable/logicalLocation/v1": "be1c1fb108ee65dcf3ac6500f1587c092134bf9be6742a146b8e08e1f37b0bc5",
            "lovable/primaryLocation/v1": "db83e1dadee481e844bee87257be0df6fce68cc54fb4b3ea1c581d3ffe2359ce",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "packet"
          },
          "projected_from_verdict": true,
          "subject": "WebUsersTab account-removal confirmation",
          "subject_kind": "object"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_4ba91f6388557b34",
        "category": "access_control",
        "name": "Anyone who can view applications can change another's assessment",
        "description": "Anyone signed in who can view applications can rewrite the AI assessment on any application, so confidential internal review records can be altered by people without edit rights.",
        "details": "Entry: A user with application_management.view supplies an application ID and assessment ID; the function accepts that permission for privileged access without checking the caller's authority over the target.\nOperation: Update the selected existing assessment through the privileged client.\nImpact: The fileScopeDecision checks prove only that the caller can READ the application and its assessment; they do not authorize mutation. The service-role client then durably resets that assessment to pending and overwrites summary/findings/risks, bypassing the table's edit/workflow_action write policy, so a view-only caller alters another's confidential review record.\n\nLocation: supabase/functions/generate-application-ai-assessment/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:03:14.434020681Z",
        "metadata": {
          "attack_path": {
            "entry": "A user with application_management.view supplies an application ID and assessment ID; the function accepts that permission for privileged access without checking the caller's authority over the target.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/generate-application-ai-assessment/index.ts"
                  },
                  "region": {
                    "startColumn": 13,
                    "startLine": 247
                  }
                }
              }
            ],
            "impact": "The fileScopeDecision checks prove only that the caller can READ the application and its assessment; they do not authorize mutation. The service-role client then durably resets that assessment to pending and overwrites summary/findings/risks, bypassing the table's edit/workflow_action write policy, so a view-only caller alters another's confidential review record.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/generate-application-ai-assessment/index.ts"
                  },
                  "region": {
                    "endColumn": 23,
                    "endLine": 424,
                    "snippet": {
                      "text": "adminClient\n        .from(\"application_ai_assessments\")\n        .select(\"id, application_id\")\n        .eq(\"id\", inboundAssessmentId)\n        .maybeSingle()"
                    },
                    "startColumn": 40,
                    "startLine": 420
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Update the selected existing assessment through the privileged client.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/generate-application-ai-assessment/index.ts"
                  },
                  "region": {
                    "endColumn": 23,
                    "endLine": 424,
                    "snippet": {
                      "text": "adminClient\n        .from(\"application_ai_assessments\")\n        .select(\"id, application_id\")\n        .eq(\"id\", inboundAssessmentId)\n        .maybeSingle()"
                    },
                    "startColumn": 40,
                    "startLine": 420
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/functions/generate-application-ai-assessment/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/generate-application-ai-assessment/index.ts"
                },
                "region": {
                  "endColumn": 23,
                  "endLine": 424,
                  "snippet": {
                    "text": "adminClient\n        .from(\"application_ai_assessments\")\n        .select(\"id, application_id\")\n        .eq(\"id\", inboundAssessmentId)\n        .maybeSingle()"
                  },
                  "startColumn": 40,
                  "startLine": 420
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "d192b7f587ee86a8aa666565d2291a96a18895a9939527f0604fc846914cb845",
            "lovable/astOperation/v1": "6f5e257e3f26ad365392dab124c17490d3cac4099ebf01382b1febda672e0575",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "170cebf6f0fff5f35b8d83f05a2dd11d329adb13c2477cd6a1107d09b65aa26e",
            "lovable/previousFindingRecheck/v1": "lov_finding_4ba91f6388557b34",
            "lovable/previousScanIdentity/v1": "lov_finding_4ba91f6388557b34",
            "lovable/primaryLocation/v1": "6dbb855486e566e61b46198957b0af8fea79d33d78899a8408437c14eaccaf93",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/generate-application-ai-assessment/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_50001ba0e6fb6b8f",
        "category": "access_control",
        "name": "Staff who propose addresses can attach out-of-scope records",
        "description": "Staff who propose addresses can attach an address to any person or company record, even outside their own scope, so other teams' address records show unverified links to unrelated parties.",
        "details": "Entry: A signed-in user can call the function granted to the authenticated database role with chosen address_id, subject_kind, subject_id, and usage details. It calls public.address_require('propose'), whose check requires a general permission but does not check the chosen target's scope.\nOperation: INSERT a new address usage association using the supplied address and subject identifiers.\nImpact: The referenced operation is the INSERT into public.address_usages (statement begins at line 316) run as the BYPASSRLS function owner, so a durable address-to-subject link created from the caller-chosen identifiers persists.\n\nLocation: public.address_usage_propose(uuid,text,uuid,text,date,text,uuid,text)",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:03:14.434020681Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in user can call the function granted to the authenticated database role with chosen address_id, subject_kind, subject_id, and usage details. It calls public.address_require('propose'), whose check requires a general permission but does not check the chosen target's scope.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 302
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 679
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 309
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 235
                  }
                }
              }
            ],
            "impact": "The referenced operation is the INSERT into public.address_usages (statement begins at line 316) run as the BYPASSRLS function owner, so a durable address-to-subject link created from the caller-chosen identifiers persists.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 315
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "INSERT a new address usage association using the supplied address and subject identifiers.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 315
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                },
                "region": {
                  "startColumn": 3,
                  "startLine": 315
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_50001ba0e6fb6b8f",
            "lovable/previousScanIdentity/v1": "lov_finding_50001ba0e6fb6b8f",
            "lovable/primaryLocation/v1": "070d63dc0b0dba3e096629d9748d5569ebd595b43d89caa785fd9b03cb32739c",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "public.address_usage_propose(uuid,text,uuid,text,date,text,uuid,text)",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_50001ba0e6fb6b8f_c76d1c81",
        "category": "access_control",
        "name": "Any signed-in user with view access can see unassigned addresses",
        "description": "Any signed-in user with address-view access can see unassigned applicants’ addresses, so personal location details are exposed beyond their regulatory scope.",
        "details": "Entry: An authenticated user granted EXECUTE can call this function; its only in-function gate requires entity_structure view permission, without checking the caller’s regulatory scope for the returned records.\nOperation: RETURN QUERY emits source records without applying the regulatory-scope check used by address_usage_visible.\nImpact: The SECURITY DEFINER body returns fp_individuals.full_name/address and registrations.applicant_name/physical_address-\u003e\u003e'street' for every unbound row, gated only by address_require('view'), which checks authentication plus entity_structure.view and never calls regulatory_scope_allows; the sibling helper address_usage_visible does scope-check, proving the omission.\n\nLocation: public.address_projection_queue()",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T07:57:11.685790929Z",
        "metadata": {
          "attack_path": {
            "entry": "An authenticated user granted EXECUTE can call this function; its only in-function gate requires entity_structure view permission, without checking the caller’s regulatory scope for the returned records.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 685
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 531
                  }
                }
              }
            ],
            "impact": "The SECURITY DEFINER body returns fp_individuals.full_name/address and registrations.applicant_name/physical_address-\u003e\u003e'street' for every unbound row, gated only by address_require('view'), which checks authentication plus entity_structure.view and never calls regulatory_scope_allows; the sibling helper address_usage_visible does scope-check, proving the omission.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 10,
                    "startLine": 536
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "RETURN QUERY emits source records without applying the regulatory-scope check used by address_usage_visible.",
            "operation_kind": "return",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 533
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                },
                "region": {
                  "startColumn": 3,
                  "startLine": 533
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousScanIdentity/v1": "lov_finding_50001ba0e6fb6b8f_c76d1c81",
            "lovable/primaryLocation/v1": "ed164299cb32e5543a96c9f49cf6572919d4c70f5baa2fd60383ea3e302d4d90",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "public.address_projection_queue()",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_58d6ba3a71524d57",
        "category": "access_control",
        "name": "A supervisor can read cases outside their assignments",
        "description": "A supervisor with general enforcement access can obtain an AI summary of any enforcement case, including cases for entities they are not assigned to, exposing confidential case details.",
        "details": "Entry: An authenticated caller with enforcement_management:view supplies scope_id for an enforcement analysis; the endpoint checks module permission but does not bind this record to the caller’s entity assignment.\nOperation: Query enforcement_actions for the caller-selected scopeId using the service-role client.\nImpact: The service-role read loads the caller-named case's description, findings, decision rationale and penalty from public.enforcement_actions and places them in facts.case, which is sent to the model and returned as the analysis, bypassing the entity-assignment gate that policy ea_select applies to authenticated reads.\n\nLocation: supabase/functions/generate-supervisory-ai-analysis/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "An authenticated caller with enforcement_management:view supplies scope_id for an enforcement analysis; the endpoint checks module permission but does not bind this record to the caller’s entity assignment.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/generate-supervisory-ai-analysis/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 890
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/generate-supervisory-ai-analysis/index.ts"
                  },
                  "region": {
                    "startColumn": 9,
                    "startLine": 934
                  }
                }
              }
            ],
            "impact": "The service-role read loads the caller-named case's description, findings, decision rationale and penalty from public.enforcement_actions and places them in facts.case, which is sent to the model and returned as the analysis, bypassing the entity-assignment gate that policy ea_select applies to authenticated reads.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/generate-supervisory-ai-analysis/index.ts"
                  },
                  "region": {
                    "endColumn": 40,
                    "endLine": 513,
                    "snippet": {
                      "text": "supa.from('enforcement_actions').select(\n        'id, entity_id, case_number, enforcement_type, status, description, findings, date_opened, notice_issued_at, response_received_at, response_summary, decision_at, decision_outcome, decision_rationale, penalty_amount, penalty_currency, monitoring_state, non_compliance_flag, non_compliance_note, updated_at',\n      ).eq('id', scopeId).maybeSingle()"
                    },
                    "startColumn": 7,
                    "startLine": 511
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/generate-supervisory-ai-analysis/index.ts"
                  },
                  "region": {
                    "endColumn": 63,
                    "endLine": 522,
                    "snippet": {
                      "text": "const row = action.data as Record\u003cstring, unknown\u003e | null;"
                    },
                    "startColumn": 5,
                    "startLine": 522
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Query enforcement_actions for the caller-selected scopeId using the service-role client.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/generate-supervisory-ai-analysis/index.ts"
                  },
                  "region": {
                    "endColumn": 40,
                    "endLine": 513,
                    "snippet": {
                      "text": "supa.from('enforcement_actions').select(\n        'id, entity_id, case_number, enforcement_type, status, description, findings, date_opened, notice_issued_at, response_received_at, response_summary, decision_at, decision_outcome, decision_rationale, penalty_amount, penalty_currency, monitoring_state, non_compliance_flag, non_compliance_note, updated_at',\n      ).eq('id', scopeId).maybeSingle()"
                    },
                    "startColumn": 7,
                    "startLine": 511
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/functions/generate-supervisory-ai-analysis/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "assembleFacts",
                  "kind": "function",
                  "name": "assembleFacts"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/generate-supervisory-ai-analysis/index.ts"
                },
                "region": {
                  "endColumn": 40,
                  "endLine": 513,
                  "snippet": {
                    "text": "supa.from('enforcement_actions').select(\n        'id, entity_id, case_number, enforcement_type, status, description, findings, date_opened, notice_issued_at, response_received_at, response_summary, decision_at, decision_outcome, decision_rationale, penalty_amount, penalty_currency, monitoring_state, non_compliance_flag, non_compliance_note, updated_at',\n      ).eq('id', scopeId).maybeSingle()"
                  },
                  "startColumn": 7,
                  "startLine": 511
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "3f4d8695564720a0f6815fd9b35ca7210bb6adb804f6504bbf2977a5355ec292",
            "lovable/astImpactContext/v1": "3f4d8695564720a0f6815fd9b35ca7210bb6adb804f6504bbf2977a5355ec292",
            "lovable/astImpactSymbol/v1": "67963d0dac7fd11ad1f010bccd72e184f7fca96aff1771aada8f426e6096a71b",
            "lovable/astLocation/v1": "f3cb0fbb7f9878680e510e0cea540c151b331eb9793d5b601419948317f5ab23",
            "lovable/astOperation/v1": "625ae43a5723f775859cd3b3ac86224ebbb8816f58b1f6d88ea2dbe25994c3e2",
            "lovable/astSymbol/v1": "67963d0dac7fd11ad1f010bccd72e184f7fca96aff1771aada8f426e6096a71b",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "ad0a8ef43406f769cf4da7a45a3a475e4dec1989f81a8f1c7ff8caad37e26453",
            "lovable/logicalLocation/v1": "21d5fe08c55d19b182f5d95295417180b74236309c2fc6a4557764eae4d0aae8",
            "lovable/primaryLocation/v1": "4dcb02c22ddd024f3863a1d134f75a105d13bd6a05f9dadc4abcb283469f6e92",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/generate-supervisory-ai-analysis/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_6768a8e01f4c2dd8",
        "category": "access_control",
        "name": "Anyone with apply permission can add address links anywhere",
        "description": "Anyone with entity-structure apply permission can create address claims against entities outside their regulatory area, so other regulators see unapproved address links on their records.",
        "details": "Entry: A signed-in user granted entity_structure apply and propose can invoke this function; its source scans bound registrations and other records without restricting them to that user's regulatory scope.\nOperation: The INSERT in the statically called public.address_usage_propose function creates an address usage for the supplied target.\nImpact: The referenced operation is the INSERT into public.address_usages (statement begins at line 316) executed under SECURITY DEFINER, persisting a durable address-to-subject link for every entity/establishment/person in the system, not only those the caller's regulator covers.\n\nLocation: public.address_project_sources()",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:50:25.94455264Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in user granted entity_structure apply and propose can invoke this function; its source scans bound registrations and other records without restricting them to that user's regulatory scope.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 686
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 561
                  }
                }
              }
            ],
            "impact": "The referenced operation is the INSERT into public.address_usages (statement begins at line 316) executed under SECURITY DEFINER, persisting a durable address-to-subject link for every entity/establishment/person in the system, not only those the caller's regulator covers.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 316
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "The INSERT in the statically called public.address_usage_propose function creates an address usage for the supplied target.",
            "operation_kind": "construct",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 316
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                },
                "region": {
                  "startColumn": 3,
                  "startLine": 316
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousScanIdentity/v1": "lov_finding_6768a8e01f4c2dd8",
            "lovable/primaryLocation/v1": "0cd0dd023ea1d098b260fcf11c6612adbe2c8fc73fcb6c721579a73b80f6cd28",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "public.address_project_sources()",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_67ed2292a99b58a9",
        "category": "access_control",
        "name": "Former committee members can still read committee votes",
        "description": "Former committee members can still read committee votes after deactivation, so confidential committee decisions remain visible to people whose access was removed.",
        "details": "Entry: The fp_committee_member_set_active function can deactivate a member, but that former member can still query fp_committee_votes; the SELECT policy checks only whether a membership row exists for their user, not whether that membership is active.\nOperation: The fp_committee_votes SELECT policy evaluates whether the user has a membership row and permits access without checking is_active.\nImpact: fp_committee_votes_read admits rows when a fp_committee_members row matches committee_id and auth.uid(); fp_committee_member_set_active only flips is_active, so the durable vote and justification rows remain readable to the deactivated member.\n\nLocation: fp_committee_votes",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T07:57:11.685790929Z",
        "metadata": {
          "attack_path": {
            "entry": "The fp_committee_member_set_active function can deactivate a member, but that former member can still query fp_committee_votes; the SELECT policy checks only whether a membership row exists for their user, not whether that membership is active.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260820151329_6250f2e3-81ea-4c19-9e55-c28e45c21f75.sql"
                  },
                  "region": {
                    "endColumn": 47,
                    "endLine": 300,
                    "startColumn": 3,
                    "startLine": 299
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260721134624_580a5cde-b8ea-400d-b7cc-c17fb4301b1d.sql"
                  },
                  "region": {
                    "endColumn": 100,
                    "endLine": 317,
                    "startColumn": 1,
                    "startLine": 312
                  }
                }
              }
            ],
            "impact": "fp_committee_votes_read admits rows when a fp_committee_members row matches committee_id and auth.uid(); fp_committee_member_set_active only flips is_active, so the durable vote and justification rows remain readable to the deactivated member.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260721134624_580a5cde-b8ea-400d-b7cc-c17fb4301b1d.sql"
                  },
                  "region": {
                    "endColumn": 14,
                    "endLine": 316,
                    "startColumn": 8,
                    "startLine": 316
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260721134624_580a5cde-b8ea-400d-b7cc-c17fb4301b1d.sql"
                  },
                  "region": {
                    "endColumn": 100,
                    "endLine": 317,
                    "startColumn": 1,
                    "startLine": 312
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "The fp_committee_votes SELECT policy evaluates whether the user has a membership row and permits access without checking is_active.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260721134624_580a5cde-b8ea-400d-b7cc-c17fb4301b1d.sql"
                  },
                  "region": {
                    "endColumn": 14,
                    "endLine": 316,
                    "startColumn": 8,
                    "startLine": 316
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Removed collaborators keep their access",
          "control_id": "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1",
          "control_ids": [
            "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1"
          ],
          "control_threat": "A removed collaborator keeps access to the resource.\n",
          "control_title": "Removing access takes effect immediately",
          "finding_family_key": "supabase/migrations/20260820151329_6250f2e3-81ea-4c19-9e55-c28e45c21f75.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260721134624_580a5cde-b8ea-400d-b7cc-c17fb4301b1d.sql"
                },
                "region": {
                  "endColumn": 14,
                  "endLine": 316,
                  "startColumn": 8,
                  "startLine": 316
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/primaryLocation/v1": "a2ad32861d87f3752ea1b07fc1fd09637f6fe490d06b6421f8e33caf111c749e",
            "lovable/unconfirmedRescans/v1": "1",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "fp_committee_votes",
          "subject_kind": "project"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_68f3be67b4370cc6",
        "category": "access_control",
        "name": "Any signed-in user can send false application notices",
        "description": "Any signed-in user can send any user a false application notice with made-up case details, so recipients may believe an application was filed, approved or rejected when it was not.",
        "details": "Entry: A signed-in user can supply an event_key and arbitrary application entity_id in the request; this path checks only for a valid signed-in identity, not permission to access that application.\nOperation: Query the caller-selected application through the privileged client without checking the signed-in user's authority over that record.\nImpact: The dispatch inserts a queued notification_dispatch_log row and a notifications row addressed to the caller-named user id, persisting a false regulatory notice in that user's inbox beyond the direct response.\n\nLocation: supabase/functions/dispatch-notification-event/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T10:11:16.135444582Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in user can supply an event_key and arbitrary application entity_id in the request; this path checks only for a valid signed-in identity, not permission to access that application.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "startColumn": 9,
                    "startLine": 1074
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 1089
                  }
                }
              }
            ],
            "impact": "The dispatch inserts a queued notification_dispatch_log row and a notifications row addressed to the caller-named user id, persisting a false regulatory notice in that user's inbox beyond the direct response.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "endColumn": 25,
                    "endLine": 1503,
                    "snippet": {
                      "text": "admin\n          .from(\"notification_dispatch_log\")\n          .insert({\n            event_key: dispatchCfg.eventKey,\n            entity_type: entity_type || null,\n            entity_id: entity_id || null,\n            recipient_user_id: isDirectEmail ? null : userId,\n            channel,\n            dedupe_key: dedupeKey,\n            status: \"queued\",\n            queued_at: new Date().toISOString(),\n            provider: channel === \"email\" ? \"smtp\" : \"in_app\",\n            reminder_window: reminder_window || null,\n            subject: channel === \"email\" ? emailSubject : title,\n            rendered_content: channel === \"email\" ? emailBody : message,\n            template_id: templateIdFor(channel),\n            template_version: templateVersionFor(channel),\n            used_fallback_template: usedFallbackFor(channel),\n            payload: {\n              vars,\n              event_key: dispatchCfg.eventKey,\n              entity_type,\n              entity_id,\n              delivery_frequency: deliveryFrequency,\n              failure_escalation: failureEscalation,\n            },\n          })\n          .select(\"id\")\n          .maybeSingle()"
                    },
                    "startColumn": 63,
                    "startLine": 1475
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Query the caller-selected application through the privileged client without checking the signed-in user's authority over that record.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "endColumn": 19,
                    "endLine": 269,
                    "snippet": {
                      "text": "admin\n    .from(\"applications\")\n    .select(\"id, applicant_id, application_number, status, regulator_id, data, current_step_id, workflow_id\")\n    .eq(\"id\", id)\n    .maybeSingle()"
                    },
                    "startColumn": 26,
                    "startLine": 265
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/functions/dispatch-notification-event/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "loadApplication",
                  "kind": "function",
                  "name": "loadApplication"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/dispatch-notification-event/index.ts"
                },
                "region": {
                  "endColumn": 19,
                  "endLine": 269,
                  "snippet": {
                    "text": "admin\n    .from(\"applications\")\n    .select(\"id, applicant_id, application_number, status, regulator_id, data, current_step_id, workflow_id\")\n    .eq(\"id\", id)\n    .maybeSingle()"
                  },
                  "startColumn": 26,
                  "startLine": 265
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "6d8e264ceb7f14b5998ffe23747ec40e2fab5b2b105b44ef848a3b90984cc4a9",
            "lovable/astImpact/v1": "8f430578bae702d6f01b30d4cb7ade221e7f63a773edebcfc4ef7fb012b90439",
            "lovable/astLocation/v1": "b78904c7dca1a3a32f1d40757716bf7d45720b1c02170c21a12651fcaf5b87c5",
            "lovable/astOperation/v1": "a2341bad03539c4ae83d9b0937b0bba0b58c9303dbc91e961ab3c285f6a342e4",
            "lovable/astSymbol/v1": "7024d931a89d49bb14a1946b0a8963cebe931912c735430c7af1f1a24011e48b",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "417ba4cd7982f7edf0993184a50d52c11a2bad00887b4c083f0cfecd5e9354b3",
            "lovable/logicalLocation/v1": "a7ad20fc22dfd9c38de9a8bd3ac195cc6e345c6846b2c6ff6c0528706d314986",
            "lovable/previousFindingRecheck/v1": "lov_finding_68f3be67b4370cc6",
            "lovable/previousScanIdentity/v1": "lov_finding_68f3be67b4370cc6",
            "lovable/primaryLocation/v1": "091faeaa60005cfc9e9abfc2afb7d87db70b5440ba6ac41e3273a40efaf03aaa",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/dispatch-notification-event/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_6e63df40ad62be65",
        "category": "access_control",
        "name": "Someone with the link can download files after revocation",
        "description": "Someone with the link can keep downloading a registration file for five minutes after its upload access is revoked, so private applicant documents remain exposed.",
        "details": "Entry: A holder of the registration capability secret submits it with a file-signing request; the public function checks that the capability is still live before signing.\nOperation: Create a five-minute signed URL for the requested registration file; this URL is not checked against the capability's revoked state after issuance.\nImpact: The sign action verifies the capability secret and live status before minting a 300-second storage signed URL; the URL is self-contained, so storage keeps serving the applicant document for up to five minutes after the capability is revoked.",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:50:25.94455264Z",
        "metadata": {
          "attack_path": {
            "entry": "A holder of the registration capability secret submits it with a file-signing request; the public function checks that the capability is still live before signing.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/registration-file-access/index.ts"
                  },
                  "region": {
                    "startColumn": 7,
                    "startLine": 110
                  }
                }
              }
            ],
            "impact": "The sign action verifies the capability secret and live status before minting a 300-second storage signed URL; the URL is self-contained, so storage keeps serving the applicant document for up to five minutes after the capability is revoked.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/registration-file-access/index.ts"
                  },
                  "region": {
                    "endColumn": 110,
                    "endLine": 122,
                    "snippet": {
                      "text": "admin.storage.from('secure-documents').createSignedUrl(path, 300)"
                    },
                    "startColumn": 45,
                    "startLine": 122
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Create a five-minute signed URL for the requested registration file; this URL is not checked against the capability's revoked state after issuance.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/registration-file-access/index.ts"
                  },
                  "region": {
                    "endColumn": 110,
                    "endLine": 122,
                    "snippet": {
                      "text": "admin.storage.from('secure-documents').createSignedUrl(path, 300)"
                    },
                    "startColumn": 45,
                    "startLine": 122
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Removed collaborators keep their access",
          "control_id": "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1",
          "control_ids": [
            "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1"
          ],
          "control_threat": "A removed collaborator keeps access to the resource.\n",
          "control_title": "Removing access takes effect immediately",
          "finding_family_key": "supabase/functions/registration-file-access/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/registration-file-access/index.ts"
                },
                "region": {
                  "endColumn": 110,
                  "endLine": 122,
                  "snippet": {
                    "text": "admin.storage.from('secure-documents').createSignedUrl(path, 300)"
                  },
                  "startColumn": 45,
                  "startLine": 122
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "2e01e4d90d7e9130aebd43dfaf1361f33292e70187ac819c885a0599cdc18675",
            "lovable/astImpactContext/v1": "3016df99413ebe788eefc743f3c98955404c7426a06b95e114ad2f7f65dd061f",
            "lovable/astImpactSymbol/v1": "6c94d8afcb070724fe4e2335ef43e0396da3d4ad2489f9fd43594b29e6a4ca7d",
            "lovable/astOperation/v1": "457787b9bcbe532fb8b2ee75c36364c331a67fb5125dc0acf36a5862e3c0d98b",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "808d732cb67cb89d5c12dbd7c198371787fcf0ede66764b64238a838d592c4a2",
            "lovable/previousFindingRecheck/v1": "lov_finding_6e63df40ad62be65",
            "lovable/previousScanIdentity/v1": "lov_finding_6e63df40ad62be65",
            "lovable/primaryLocation/v1": "ab3e09ecfbb526edf60f9b428f8789cf45db0477a3d1ad78d50a627d4ac5cd45",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "",
          "subject_kind": "project"
        }
      },
      {
        "id": "CLIENT_SIDE_AUTH",
        "internal_id": "lov_finding_74517e607c4bdb04",
        "category": "account_security",
        "name": "Supervisory staff can read findings from other domains",
        "description": "Any workspace member with a supervisory view role can read nonconfidential findings from other domains, so case details cross team boundaries.",
        "details": "Entry: A signed-in member with a supervisory view permission but not the finding's domain permission controls the finding id in the route; the route gate selects the target finding's domain module, while a direct read uses the broader database policy.\nOperation: The finding workspace reads the full finding by the user-controlled id.\nImpact: useSupervisoryFinding selects '*' from public.supervisory_finding by caller-supplied id; supervisory_finding_can_read admits any of five domain view permissions for non-confidential rows regardless of the row's domain_code, so a member the FindingDomainRoute gate denies still receives the full durable finding row.\n\nLocation: src/routes/FindingDomainRoute.tsx",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T12:07:29.410706032Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in member with a supervisory view permission but not the finding's domain permission controls the finding id in the route; the route gate selects the target finding's domain module, while a direct read uses the broader database policy.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/routes/FindingDomainRoute.tsx"
                  },
                  "region": {
                    "endColumn": 57,
                    "endLine": 55,
                    "startColumn": 3,
                    "startLine": 46
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/routes/ExaminationDomainRoute.tsx"
                  },
                  "region": {
                    "endColumn": 2,
                    "endLine": 37,
                    "startColumn": 1,
                    "startLine": 26
                  }
                }
              }
            ],
            "impact": "useSupervisoryFinding selects '*' from public.supervisory_finding by caller-supplied id; supervisory_finding_can_read admits any of five domain view permissions for non-confidential rows regardless of the row's domain_code, so a member the FindingDomainRoute gate denies still receives the full durable finding row.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/hooks/useSupervisoryFinding.ts"
                  },
                  "region": {
                    "endColumn": 115,
                    "endLine": 148,
                    "snippet": {
                      "text": "sb.from('supervisory_finding').select('*').eq('id', id).maybeSingle()"
                    },
                    "startColumn": 46,
                    "startLine": 148
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "The finding workspace reads the full finding by the user-controlled id.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/hooks/useSupervisoryFinding.ts"
                  },
                  "region": {
                    "endColumn": 115,
                    "endLine": 148,
                    "snippet": {
                      "text": "sb.from('supervisory_finding').select('*').eq('id', id).maybeSingle()"
                    },
                    "startColumn": 46,
                    "startLine": 148
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Gated content or actions can be reached without passing the gate",
          "control_id": "LOV.AUTH.SERVER_ENFORCED_SHARED_PASSWORD.V1",
          "control_ids": [
            "LOV.AUTH.SERVER_ENFORCED_SHARED_PASSWORD.V1"
          ],
          "control_threat": "A visitor or lower-privilege user bypasses the displayed gate, reads its content from browser assets, or invokes the gated action directly without obtaining the authority the gate requires.\n",
          "control_title": "Sign-in, PIN, and password gates protect the content and actions themselves",
          "finding_family_key": "src/routes/FindingDomainRoute.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "queryFn",
                  "kind": "method",
                  "name": "queryFn"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/hooks/useSupervisoryFinding.ts"
                },
                "region": {
                  "endColumn": 115,
                  "endLine": 148,
                  "snippet": {
                    "text": "sb.from('supervisory_finding').select('*').eq('id', id).maybeSingle()"
                  },
                  "startColumn": 46,
                  "startLine": 148
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "6c951f6747c0b450e197ba750645103779e52707841ddd283bd1cdff325018d1",
            "lovable/astImpact/v1": "c4d8f9be4ca57c16a8c518a2ffabe2be09965e680f018c3e662b640ec0fa82e5",
            "lovable/astImpactContext/v1": "6c951f6747c0b450e197ba750645103779e52707841ddd283bd1cdff325018d1",
            "lovable/astImpactSymbol/v1": "2e3172b7d4f652e62cb0d39c02cdd694fd09ccf0c62e1616bba0ef81eb6deb83",
            "lovable/astLocation/v1": "c8e35328e234482afc34c0fc0471fa54e464281fc85bc77f8e3dd1f19052835d",
            "lovable/astOperation/v1": "9bbec3fd14c6e599aaea4177bf87f9cddf8ac1febe356d6b008eb24c8ec2e29a",
            "lovable/astSymbol/v1": "2e3172b7d4f652e62cb0d39c02cdd694fd09ccf0c62e1616bba0ef81eb6deb83",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "dce2f9cf514fe9cdad96b94b96f08c161858dea48a9cfddc15acfcdbc0e9fda7",
            "lovable/logicalLocation/v1": "b64cb1b4e543997afe69bc39083c29db7fbd0cfb442aaa0f57f7fb8be792a3c2",
            "lovable/previousFindingRecheck/v1": "lov_finding_74517e607c4bdb04",
            "lovable/previousScanIdentity/v1": "lov_finding_74517e607c4bdb04",
            "lovable/primaryLocation/v1": "3b8a717710698d1814a5d91b7c8c84a9e7440b7eec4ff42c9a11e87d1b043db3",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "src/routes/FindingDomainRoute.tsx",
          "subject_kind": "file"
        }
      },
      {
        "id": "CLIENT_SIDE_AUTH",
        "internal_id": "lov_finding_7671586368e1cd99",
        "category": "access_control",
        "name": "Applicants can skip required information requests",
        "description": "An applicant can mark every request as answered without providing information, so review can resume without the requested evidence.",
        "details": "Entry: An applicant controls the response text in the application response form; the form passes an empty value to the granted public.application_rfi_submit_response function, which permits the applicant to mutate the application.\nOperation: Sets the RFI item's response_status to responded even when the inserted response text is null.\nImpact: application_rfi_submit_response stores NULLIF(btrim(coalesce(p_response_text,'')),'') with no requirement that text or file_upload_ids be non-empty, then durably sets application_rfi_items.response_status='responded', application_rfis.status='responded' and resumed_at=now() on the paused approval step, lifting the SLA pause with no evidence supplied.\n\nLocation: public.application_rfi_responses",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T10:41:48.368863101Z",
        "metadata": {
          "attack_path": {
            "entry": "An applicant controls the response text in the application response form; the form passes an empty value to the granted public.application_rfi_submit_response function, which permits the applicant to mutate the application.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/applications/ApplicationRfiTab.tsx"
                  },
                  "region": {
                    "startColumn": 11,
                    "startLine": 391
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260813080019_8dcd346a-91b4-44d9-ab6f-1ddd5af56eba.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 82
                  }
                }
              }
            ],
            "impact": "application_rfi_submit_response stores NULLIF(btrim(coalesce(p_response_text,'')),'') with no requirement that text or file_upload_ids be non-empty, then durably sets application_rfi_items.response_status='responded', application_rfis.status='responded' and resumed_at=now() on the paused approval step, lifting the SLA pause with no evidence supplied.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260813080019_8dcd346a-91b4-44d9-ab6f-1ddd5af56eba.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 54
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260813080019_8dcd346a-91b4-44d9-ab6f-1ddd5af56eba.sql"
                  },
                  "region": {
                    "startColumn": 7,
                    "startLine": 66
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Sets the RFI item's response_status to responded even when the inserted response text is null.",
            "operation_kind": "update",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260813080019_8dcd346a-91b4-44d9-ab6f-1ddd5af56eba.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 54
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Users can award themselves a role, money, or a win",
          "control_id": "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1",
          "control_ids": [
            "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1"
          ],
          "control_threat": "The caller supplies the answer and the server records it, so a user awards themselves privilege, money, or a win.\n",
          "control_title": "Decisions that grant value or privilege derive from server state",
          "finding_family_key": "src/components/applications/ApplicationRfiTab.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260813080019_8dcd346a-91b4-44d9-ab6f-1ddd5af56eba.sql"
                },
                "region": {
                  "startColumn": 3,
                  "startLine": 54
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_7671586368e1cd99",
            "lovable/previousScanIdentity/v1": "lov_finding_7671586368e1cd99",
            "lovable/primaryLocation/v1": "bca3f24825e138418fd11e4b379b42b95365b06293481903f6ab069c90451f89",
            "lovable/unconfirmedRescans/v1": "1",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "public.application_rfi_responses",
          "subject_kind": "object"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_7e9b23908d658dee_9957626b",
        "category": "access_control",
        "name": "Address staff can attach links outside their scope",
        "description": "Staff who can propose addresses can link any address to entities, establishments or people overseen by another regulator, so those records show unverified address links.",
        "details": "Entry: An authenticated user with the propose permission supplies the address and subject identifiers to this callable function; it checks only the general propose permission, not whether the user may act on those targets.\nOperation: Inserts a new address-usage row with the supplied address and subject identifiers without checking the caller's scope for either target.\nImpact: Durable INSERT into public.address_usages at line 316 for a caller-chosen address/subject; the row is then readable by staff scoped to the victim subject through policy address_usages_read (line 230).\n\nLocation: public.address_usage_propose(uuid,text,uuid,text,date,text,uuid,text)",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T12:07:29.410706032Z",
        "metadata": {
          "attack_path": {
            "entry": "An authenticated user with the propose permission supplies the address and subject identifiers to this callable function; it checks only the general propose permission, not whether the user may act on those targets.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "security-database-snapshot/7dff4819a570897f10eb5ab370e37bc07154811d6e95c409f9bae7dd539d5cf6.sql"
                  },
                  "region": {
                    "endLine": 28,
                    "snippet": {
                      "text": "CREATE OR REPLACE FUNCTION public.address_usage_propose(_address_id uuid, _subject_kind text, _subject_id uuid, _usage_type text, _effective_from date DEFAULT CURRENT_DATE, _source_kind text DEFAULT 'MANUAL'::text, _source_id uuid DEFAULT NULL::uuid, _source_detail text DEFAULT NULL::text)\n RETURNS uuid\n LANGUAGE plpgsql\n SECURITY DEFINER\n SET search_path TO 'public'\nAS $function$\nDECLARE _uid uuid; _id uuid;\nBEGIN\n  _uid := public.address_require('propose');\n\n  SELECT id INTO _id FROM public.address_usages\n   WHERE address_id = _address_id AND subject_kind = _subject_kind\n     AND subject_id = _subject_id AND usage_type = _usage_type\n     AND effective_from = _effective_from;\n  IF _id IS NOT NULL THEN RETURN _id; END IF;  -- idempotent\n\n  INSERT INTO public.address_usages (address_id, subject_kind, subject_id, usage_type,\n                                     effective_from, source_kind, source_id, source_detail, created_by)\n  VALUES (_address_id, _subject_kind, _subject_id, _usage_type,\n          _effective_from, _source_kind, _source_id, _source_detail, _uid)\n  RETURNING id INTO _id;\n\n  PERFORM public.address_audit(_uid, 'address_usage.proposed', 'address_usage', _id, NULL,\n    jsonb_build_object('address_id', _address_id, 'subject_kind', _subject_kind,\n                       'subject_id', _subject_id, 'usage_type', _usage_type,\n                       'effective_from', _effective_from, 'source_kind', _source_kind), NULL);\n  RETURN _id;\nEND $function$"
                    },
                    "startColumn": 1,
                    "startLine": 1
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 302
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 308
                  }
                }
              }
            ],
            "impact": "Durable INSERT into public.address_usages at line 316 for a caller-chosen address/subject; the row is then readable by staff scoped to the victim subject through policy address_usages_read (line 230).",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 316
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Inserts a new address-usage row with the supplied address and subject identifiers without checking the caller's scope for either target.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 316
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "security-database-snapshot/7dff4819a570897f10eb5ab370e37bc07154811d6e95c409f9bae7dd539d5cf6.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                },
                "region": {
                  "startColumn": 3,
                  "startLine": 316
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpactContext/v1": "e9dae87517e8559dac4baddac04348f7cd649469bbe0ab3acca8c6212933f080",
            "lovable/astImpactSymbol/v1": "2e3172b7d4f652e62cb0d39c02cdd694fd09ccf0c62e1616bba0ef81eb6deb83",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_7e9b23908d658dee_9957626b",
            "lovable/previousScanIdentity/v1": "lov_finding_7e9b23908d658dee_9957626b",
            "lovable/primaryLocation/v1": "0cd0dd023ea1d098b260fcf11c6612adbe2c8fc73fcb6c721579a73b80f6cd28",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "public.address_usage_propose(uuid,text,uuid,text,date,text,uuid,text)",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_7e9b23908d658dee_9af11e37",
        "category": "access_control",
        "name": "Address proposers can link another entity's address",
        "description": "Any signed-in user with address proposal access can attach an address to an entity outside their scope, so regulatory address records can be changed without authority.",
        "details": "Entry: A signed-in user with the propose permission supplies an address ID and subject ID to this callable function; its only authorization gate checks the user's general propose permission, not access to those targets.\nOperation: Insert a proposed address-usage row linked to the supplied address and subject identifiers.\nImpact: SECURITY DEFINER INSERT at line 316 persists an address_usages row (PROPOSED) for a caller-chosen address and subject into a shared table; address_usages_read (line 230) exposes it to staff scoped to the victim subject.\n\nLocation: public.address_usage_propose(uuid,text,uuid,text,date,text,uuid,text)",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T12:07:29.410706032Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in user with the propose permission supplies an address ID and subject ID to this callable function; its only authorization gate checks the user's general propose permission, not access to those targets.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "security-database-snapshot/7dff4819a570897f10eb5ab370e37bc07154811d6e95c409f9bae7dd539d5cf6.sql"
                  },
                  "region": {
                    "endLine": 28,
                    "snippet": {
                      "text": "CREATE OR REPLACE FUNCTION public.address_usage_propose(_address_id uuid, _subject_kind text, _subject_id uuid, _usage_type text, _effective_from date DEFAULT CURRENT_DATE, _source_kind text DEFAULT 'MANUAL'::text, _source_id uuid DEFAULT NULL::uuid, _source_detail text DEFAULT NULL::text)\n RETURNS uuid\n LANGUAGE plpgsql\n SECURITY DEFINER\n SET search_path TO 'public'\nAS $function$\nDECLARE _uid uuid; _id uuid;\nBEGIN\n  _uid := public.address_require('propose');\n\n  SELECT id INTO _id FROM public.address_usages\n   WHERE address_id = _address_id AND subject_kind = _subject_kind\n     AND subject_id = _subject_id AND usage_type = _usage_type\n     AND effective_from = _effective_from;\n  IF _id IS NOT NULL THEN RETURN _id; END IF;  -- idempotent\n\n  INSERT INTO public.address_usages (address_id, subject_kind, subject_id, usage_type,\n                                     effective_from, source_kind, source_id, source_detail, created_by)\n  VALUES (_address_id, _subject_kind, _subject_id, _usage_type,\n          _effective_from, _source_kind, _source_id, _source_detail, _uid)\n  RETURNING id INTO _id;\n\n  PERFORM public.address_audit(_uid, 'address_usage.proposed', 'address_usage', _id, NULL,\n    jsonb_build_object('address_id', _address_id, 'subject_kind', _subject_kind,\n                       'subject_id', _subject_id, 'usage_type', _usage_type,\n                       'effective_from', _effective_from, 'source_kind', _source_kind), NULL);\n  RETURN _id;\nEND $function$"
                    },
                    "startColumn": 1,
                    "startLine": 1
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 301
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 308
                  }
                }
              }
            ],
            "impact": "SECURITY DEFINER INSERT at line 316 persists an address_usages row (PROPOSED) for a caller-chosen address and subject into a shared table; address_usages_read (line 230) exposes it to staff scoped to the victim subject.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 316
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Insert a proposed address-usage row linked to the supplied address and subject identifiers.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 316
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "security-database-snapshot/7dff4819a570897f10eb5ab370e37bc07154811d6e95c409f9bae7dd539d5cf6.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260830151912_50ee33c0-a6a3-4262-9f8c-c7d13d3ad95b.sql"
                },
                "region": {
                  "startColumn": 3,
                  "startLine": 316
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_7e9b23908d658dee_9af11e37",
            "lovable/previousScanIdentity/v1": "lov_finding_7e9b23908d658dee_9af11e37",
            "lovable/primaryLocation/v1": "0cd0dd023ea1d098b260fcf11c6612adbe2c8fc73fcb6c721579a73b80f6cd28",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "public.address_usage_propose(uuid,text,uuid,text,date,text,uuid,text)",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_80d5dd5ef22b925f",
        "category": "access_control",
        "name": "A correspondence participant can fake another user's attachment",
        "description": "A user who can access a correspondence thread can make a made-up file name appear in another user's thread export, so recipients may rely on a false record.",
        "details": "Entry: A signed-in user who can access a thread invokes the attachment-adding function with that authorized thread and a message identifier belonging to another thread; the function checks only visibility of the supplied thread, not whether the message belongs to it.\nOperation: Insert an attachment row with the supplied message identifier without checking that the message belongs to the authorized thread.\nImpact: The definer insert durably stores the caller-supplied message_id and file name; correspondence_export_manifest aggregates attachments by a.message_id = m.id with no thread filter, so another thread's export renders the forged file name.\n\nLocation: public.add_correspondence_attachment(uuid,text,text,int4,text,uuid)",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:50:25.94455264Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in user who can access a thread invokes the attachment-adding function with that authorized thread and a message identifier belonging to another thread; the function checks only visibility of the supplied thread, not whether the message belongs to it.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260731093113_67d2e832-1fd3-4049-bf9f-28036fdfef2b.sql"
                  },
                  "region": {
                    "endColumn": 120,
                    "endLine": 453,
                    "startColumn": 1,
                    "startLine": 453
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260731093113_67d2e832-1fd3-4049-bf9f-28036fdfef2b.sql"
                  },
                  "region": {
                    "endColumn": 49,
                    "endLine": 419,
                    "startColumn": 3,
                    "startLine": 419
                  }
                }
              }
            ],
            "impact": "The definer insert durably stores the caller-supplied message_id and file name; correspondence_export_manifest aggregates attachments by a.message_id = m.id with no thread filter, so another thread's export renders the forged file name.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260731093113_67d2e832-1fd3-4049-bf9f-28036fdfef2b.sql"
                  },
                  "region": {
                    "endColumn": 106,
                    "endLine": 430,
                    "startColumn": 3,
                    "startLine": 429
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/lib/correspondence/exportThread.ts"
                  },
                  "region": {
                    "endColumn": 108,
                    "endLine": 81,
                    "snippet": {
                      "text": "m.attachments?.length ? `\u003cfooter\u003eAttachments: ${m.attachments.map(esc).join(', ')}\u003c/footer\u003e` : ''"
                    },
                    "startColumn": 11,
                    "startLine": 81
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Insert an attachment row with the supplied message identifier without checking that the message belongs to the authorized thread.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260731093113_67d2e832-1fd3-4049-bf9f-28036fdfef2b.sql"
                  },
                  "region": {
                    "endColumn": 106,
                    "endLine": 430,
                    "startColumn": 3,
                    "startLine": 429
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/migrations/20260731093113_67d2e832-1fd3-4049-bf9f-28036fdfef2b.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260731093113_67d2e832-1fd3-4049-bf9f-28036fdfef2b.sql"
                },
                "region": {
                  "endColumn": 106,
                  "endLine": 430,
                  "startColumn": 3,
                  "startLine": 429
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpactContext/v1": "0810bd9bc88177861acaa64e39d3018eef1e97f6cc3cf87806ae9009c544a348",
            "lovable/astImpactSymbol/v1": "0ea81904cb9557d30b318dbdcce551ce92abb5e344436c7caaf7240a4a0c7a73",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_80d5dd5ef22b925f",
            "lovable/previousScanIdentity/v1": "lov_finding_80d5dd5ef22b925f",
            "lovable/primaryLocation/v1": "9067f68e7721177f6bd3647b33198792660c9591835399c9c7d5e95bd04cc54d",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "public.add_correspondence_attachment(uuid,text,text,int4,text,uuid)",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_825f27a4df4a71f2",
        "category": "access_control",
        "name": "Someone with an export link can keep access after removal",
        "description": "Someone with an old link can download audit records for five minutes after export access is removed, so confidential activity records remain exposed.",
        "details": "Entry: A user with the export permission can request a download link for their own export; the page opens the returned link directly.\nOperation: Create a signed link for the user's export file with a 300-second lifetime, bypassing any later permission check when the link is used.\nImpact: The download action signs a 300-second URL for the audit-exports object with the service-role storage client, so the bearer URL keeps returning the exported audit-log CSV after the caller's audit_management.export grant is withdrawn; AuditExport opens the returned URL directly.\n\nLocation: audit export signed links",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "A user with the export permission can request a download link for their own export; the page opens the returned link directly.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/AuditExport.tsx"
                  },
                  "region": {
                    "startColumn": 17,
                    "startLine": 209
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/audit-export/index.ts"
                  },
                  "region": {
                    "startColumn": 18,
                    "startLine": 20
                  }
                }
              }
            ],
            "impact": "The download action signs a 300-second URL for the audit-exports object with the service-role storage client, so the bearer URL keeps returning the exported audit-log CSV after the caller's audit_management.export grant is withdrawn; AuditExport opens the returned URL directly.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/audit-export/index.ts"
                  },
                  "region": {
                    "endColumn": 36,
                    "endLine": 96,
                    "snippet": {
                      "text": "admin.storage.from('audit-exports')\n        .createSignedUrl(path, 300)"
                    },
                    "startColumn": 37,
                    "startLine": 95
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/AuditExport.tsx"
                  },
                  "region": {
                    "endColumn": 46,
                    "endLine": 114,
                    "snippet": {
                      "text": "window.open((data as any).url, '_blank');"
                    },
                    "startColumn": 5,
                    "startLine": 114
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Create a signed link for the user's export file with a 300-second lifetime, bypassing any later permission check when the link is used.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/audit-export/index.ts"
                  },
                  "region": {
                    "endColumn": 36,
                    "endLine": 96,
                    "snippet": {
                      "text": "admin.storage.from('audit-exports')\n        .createSignedUrl(path, 300)"
                    },
                    "startColumn": 37,
                    "startLine": 95
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Removed collaborators keep their access",
          "control_id": "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1",
          "control_ids": [
            "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1"
          ],
          "control_threat": "A removed collaborator keeps access to the resource.\n",
          "control_title": "Removing access takes effect immediately",
          "finding_family_key": "src/pages/admin/AuditExport.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/audit-export/index.ts"
                },
                "region": {
                  "endColumn": 36,
                  "endLine": 96,
                  "snippet": {
                    "text": "admin.storage.from('audit-exports')\n        .createSignedUrl(path, 300)"
                  },
                  "startColumn": 37,
                  "startLine": 95
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "ddbfb4fc22845ccdf2fc35c54a7a36956e0c33e3964678ef6789802861b6018f",
            "lovable/astImpactContext/v1": "60248e61ff45fc4070963a444a65f1267b8a076ca043cc2607062be24e2772e0",
            "lovable/astImpactSymbol/v1": "7e13ddf0a240ebdc166da714369b403c2f8369af5177c0e4fcd570bb014a4ff6",
            "lovable/astOperation/v1": "526075c73b4db37d0f950fe1a636b8279b5fb2e31c65919de220057475b2f616",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "d4a02ee945d2054f80eb83c982a336306fe00d18db75f080ec52f513fbf742a5",
            "lovable/primaryLocation/v1": "f428f6f9178e104b4af0f169a53559221880b990c23fae4cd6d288bcdd13db77",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "audit export signed links",
          "subject_kind": "project"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_85c24b63f0559571",
        "category": "access_control",
        "name": "Someone with a file link can keep access after removal",
        "description": "Someone with a file link can open an application document for five minutes after access is removed, so confidential files remain exposed.",
        "details": "Entry: A user can request a view or download link from an application document row; the browser receives a signed link with a five-minute lifetime.\nOperation: Create a signed storage link valid for 300 seconds, which is not rechecked against current application access when the link is used.\nImpact: The 300-second signed storage URL is validated by signature alone at the storage service, so once the caller's access to the application is withdrawn the already-issued link still returns the document; the window is capped at five minutes and requires the holder to already possess the link.\n\nLocation: application document signed links",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "A user can request a view or download link from an application document row; the browser receives a signed link with a five-minute lifetime.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/applications/ApplicationDocumentsPanel.tsx"
                  },
                  "region": {
                    "startColumn": 17,
                    "startLine": 148
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/applications/ApplicationDocumentsPanel.tsx"
                  },
                  "region": {
                    "startColumn": 17,
                    "startLine": 159
                  }
                }
              }
            ],
            "impact": "The 300-second signed storage URL is validated by signature alone at the storage service, so once the caller's access to the application is withdrawn the already-issued link still returns the document; the window is capped at five minutes and requires the holder to already possess the link.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/applications/ApplicationDocumentsPanel.tsx"
                  },
                  "region": {
                    "endColumn": 102,
                    "endLine": 39,
                    "snippet": {
                      "text": "supabase.storage.from(bucket).createSignedUrl(doc.storagePath, 300)"
                    },
                    "startColumn": 35,
                    "startLine": 39
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/applications/ApplicationDocumentsPanel.tsx"
                  },
                  "region": {
                    "endColumn": 37,
                    "endLine": 65,
                    "snippet": {
                      "text": "fetch(url)"
                    },
                    "startColumn": 27,
                    "startLine": 65
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Create a signed storage link valid for 300 seconds, which is not rechecked against current application access when the link is used.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/applications/ApplicationDocumentsPanel.tsx"
                  },
                  "region": {
                    "endColumn": 102,
                    "endLine": 39,
                    "snippet": {
                      "text": "supabase.storage.from(bucket).createSignedUrl(doc.storagePath, 300)"
                    },
                    "startColumn": 35,
                    "startLine": 39
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Removed collaborators keep their access",
          "control_id": "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1",
          "control_ids": [
            "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1"
          ],
          "control_threat": "A removed collaborator keeps access to the resource.\n",
          "control_title": "Removing access takes effect immediately",
          "finding_family_key": "src/components/applications/ApplicationDocumentsPanel.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "signedUrlFor",
                  "kind": "function",
                  "name": "signedUrlFor"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/components/applications/ApplicationDocumentsPanel.tsx"
                },
                "region": {
                  "endColumn": 102,
                  "endLine": 39,
                  "snippet": {
                    "text": "supabase.storage.from(bucket).createSignedUrl(doc.storagePath, 300)"
                  },
                  "startColumn": 35,
                  "startLine": 39
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "100ff3e3d4a63879c5be24999ddad0a300934af1a474011a812055f527514c95",
            "lovable/astImpactContext/v1": "dc0e69e9f9d32d4492b70931c4a4260ed2ce8312516c13744fb9bfeb321499c6",
            "lovable/astImpactSymbol/v1": "72a74e6e59ee90b404683ade2427cc52cf495047acb8d1457d9fdf329b9b62ab",
            "lovable/astLocation/v1": "738c6cfda218c31046dc52abe62979ea396d0beef1b7cd762d8af9ecc2394321",
            "lovable/astOperation/v1": "4082840ee227d8e97a8368dcde20c4e38f4df9445b65e31dffa0e731b2b5f0d1",
            "lovable/astSymbol/v1": "8c044f1b4040d987fbd4952a99702ef5801e0978039f78d6c1e31f379e14e530",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "4204b59a9436447702f51791d25d7e7f2b11b15e9fa7d4a32b198ca9271e544b",
            "lovable/logicalLocation/v1": "a21f4e7125f89bff400e12082c61b66c5774d6e35dc06f5394c10a4726ad6886",
            "lovable/primaryLocation/v1": "afdd5099d1b1ba389ede691d268c6aa66e2299c476d71b52b47d5d0a5d8a8c80",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "application document signed links",
          "subject_kind": "project"
        }
      },
      {
        "id": "INPUT_VALIDATION",
        "internal_id": "lov_finding_86b2c5d25a2b38d0",
        "category": "unsafe_input",
        "name": "A settings editor can run code through type removal",
        "description": "A settings editor can run code in another editor’s browser through type removal, so their signed-in session and records can be exposed or changed.",
        "details": "Entry: A settings editor supplies and saves a master-data type name; another editor opens the confirmation to remove that type.\nOperation: SweetAlert renders the type-removal confirmation using the saved type name as HTML.\nImpact: The type name is durably stored via upsertType (line 104) and handleDeleteType interpolates it into Swal.fire html unescaped (line 116), so a crafted name executes script in another settings user's authenticated browser when they open the delete prompt. Attacker must already hold the same privileged settings role, hence warn.\n\nLocation: MasterDataManagement type removal confirmation",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "A settings editor supplies and saves a master-data type name; another editor opens the confirmation to remove that type.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterDataManagement.tsx"
                  },
                  "region": {
                    "endColumn": 95,
                    "endLine": 288,
                    "startColumn": 39,
                    "startLine": 288
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterDataManagement.tsx"
                  },
                  "region": {
                    "endColumn": 51,
                    "endLine": 104,
                    "startColumn": 27,
                    "startLine": 104
                  }
                }
              }
            ],
            "impact": "The type name is durably stored via upsertType (line 104) and handleDeleteType interpolates it into Swal.fire html unescaped (line 116), so a crafted name executes script in another settings user's authenticated browser when they open the delete prompt. Attacker must already hold the same privileged settings role, hence warn.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterDataManagement.tsx"
                  },
                  "region": {
                    "endColumn": 7,
                    "endLine": 123,
                    "snippet": {
                      "text": "Swal.fire({\n      title: 'Delete master data type?',\n      html: `\u003cdiv style=\"text-align:left\"\u003eYou are about to permanently delete \u003cb\u003e${t?.name ?? 'this type'}\u003c/b\u003e.${itemCount ? `\u003cbr/\u003e\u003cbr/\u003eThis may also affect \u003cb\u003e${itemCount}\u003c/b\u003e related item(s).` : ''}\u003cbr/\u003e\u003cbr/\u003eThis action cannot be undone.\u003c/div\u003e`,\n      icon: 'warning',\n      showCancelButton: true,\n      confirmButtonText: 'Yes, delete',\n      cancelButtonText: 'Cancel',\n      confirmButtonColor: 'hsl(0 84% 60%)',\n      focusCancel: true,\n    })"
                    },
                    "startColumn": 23,
                    "startLine": 114
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterDataManagement.tsx"
                  },
                  "region": {
                    "endColumn": 106,
                    "endLine": 116,
                    "snippet": {
                      "text": "t?.name ?? 'this type'"
                    },
                    "startColumn": 84,
                    "startLine": 116
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "SweetAlert renders the type-removal confirmation using the saved type name as HTML.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterDataManagement.tsx"
                  },
                  "region": {
                    "endColumn": 7,
                    "endLine": 123,
                    "snippet": {
                      "text": "Swal.fire({\n      title: 'Delete master data type?',\n      html: `\u003cdiv style=\"text-align:left\"\u003eYou are about to permanently delete \u003cb\u003e${t?.name ?? 'this type'}\u003c/b\u003e.${itemCount ? `\u003cbr/\u003e\u003cbr/\u003eThis may also affect \u003cb\u003e${itemCount}\u003c/b\u003e related item(s).` : ''}\u003cbr/\u003e\u003cbr/\u003eThis action cannot be undone.\u003c/div\u003e`,\n      icon: 'warning',\n      showCancelButton: true,\n      confirmButtonText: 'Yes, delete',\n      cancelButtonText: 'Cancel',\n      confirmButtonColor: 'hsl(0 84% 60%)',\n      focusCancel: true,\n    })"
                    },
                    "startColumn": 23,
                    "startLine": 114
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Submitted text can run as a script in other users' browsers",
          "control_id": "LOV.IN.BROWSER_OUTPUT_ESCAPING.V1",
          "control_ids": [
            "LOV.IN.BROWSER_OUTPUT_ESCAPING.V1"
          ],
          "control_threat": "An attacker's script runs in another user's session and acts as that user.\n",
          "control_title": "Caller input is escaped before it reaches a browser",
          "finding_family_key": "src/pages/admin/MasterDataManagement.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "handleDeleteType",
                  "kind": "function",
                  "name": "handleDeleteType"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/pages/admin/MasterDataManagement.tsx"
                },
                "region": {
                  "endColumn": 7,
                  "endLine": 123,
                  "snippet": {
                    "text": "Swal.fire({\n      title: 'Delete master data type?',\n      html: `\u003cdiv style=\"text-align:left\"\u003eYou are about to permanently delete \u003cb\u003e${t?.name ?? 'this type'}\u003c/b\u003e.${itemCount ? `\u003cbr/\u003e\u003cbr/\u003eThis may also affect \u003cb\u003e${itemCount}\u003c/b\u003e related item(s).` : ''}\u003cbr/\u003e\u003cbr/\u003eThis action cannot be undone.\u003c/div\u003e`,\n      icon: 'warning',\n      showCancelButton: true,\n      confirmButtonText: 'Yes, delete',\n      cancelButtonText: 'Cancel',\n      confirmButtonColor: 'hsl(0 84% 60%)',\n      focusCancel: true,\n    })"
                  },
                  "startColumn": 23,
                  "startLine": 114
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "82c88f9fc3ce553d9d6eb1bf18ed704457e8ce10e24bddf6d3d20952e0b9d17f",
            "lovable/astImpact/v1": "b0783037c64a516780398a44dff45b1a11f13407b99c23db2ff94dc2ecc4311e",
            "lovable/astImpactContext/v1": "82c88f9fc3ce553d9d6eb1bf18ed704457e8ce10e24bddf6d3d20952e0b9d17f",
            "lovable/astImpactSymbol/v1": "6c021de5da475e9cacb1325156f72ce74e3456c715b1d2ddf42610270d6cd400",
            "lovable/astLocation/v1": "0d23eb10a53942fabdd5544a62016312fe95764968fb65ed24749bb55ff563d2",
            "lovable/astOperation/v1": "0afb94e9e4c45ae2651241fa8f3309a90c606be0e7177593dac228d96d105932",
            "lovable/astSymbol/v1": "6c021de5da475e9cacb1325156f72ce74e3456c715b1d2ddf42610270d6cd400",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "8b06da7446fb225e2f1cbe541b4c9438cd1d5201c3d757b7fcd83bffe601b0d0",
            "lovable/logicalLocation/v1": "ce1e6ff9f7a31ae2efd147408a3ab9c81febe27fc173e4050456de3130c6a79c",
            "lovable/primaryLocation/v1": "96b49131e8096e27526d43441b3e8ffabb61ce18abb56f25a7edfee5f656cb48",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "packet"
          },
          "projected_from_verdict": true,
          "subject": "MasterDataManagement type removal confirmation",
          "subject_kind": "object"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_87de987b5600a41b",
        "category": "abusable_endpoints",
        "name": "Settings managers can send requests to arbitrary sites",
        "description": "Anyone with settings access can make your app send a probe request to a public website they choose, so outside services see requests coming from your system.",
        "details": "Entry: A settings manager can enter and save an arbitrary HTTPS destination in an integration record, then request a probe for that record; the probe does not restrict its target to a server-defined host list.\nOperation: Fetch the stored integration URL selected by the request.\nImpact: Handler GETs the settings-written conn.base_url with redirects disabled, discards the body (res.arrayBuffer), and returns only reachability, HTTP status and latency. checkDestination blocks only non-https, credentials-in-URL and private/internal/DNS-private hosts, so any public host remains a request-chosen destination; effect is a blind probe from the platform.\n\nLocation: integration-test-connection",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:03:14.434020681Z",
        "metadata": {
          "attack_path": {
            "entry": "A settings manager can enter and save an arbitrary HTTPS destination in an integration record, then request a probe for that record; the probe does not restrict its target to a server-defined host list.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/settings/IntegrationSettings.tsx"
                  },
                  "region": {
                    "startColumn": 13,
                    "startLine": 559
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260804072237_9e528286-857c-42cd-b112-f5047ee5648d.sql"
                  },
                  "region": {
                    "startColumn": 7,
                    "startLine": 332
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/integration-test-connection/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 23
                  }
                }
              }
            ],
            "impact": "Handler GETs the settings-written conn.base_url with redirects disabled, discards the body (res.arrayBuffer), and returns only reachability, HTTP status and latency. checkDestination blocks only non-https, credentials-in-URL and private/internal/DNS-private hosts, so any public host remains a request-chosen destination; effect is a blind probe from the platform.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/integration-test-connection/index.ts"
                  },
                  "region": {
                    "endColumn": 11,
                    "endLine": 66,
                    "snippet": {
                      "text": "fetch(conn.base_url, {\n          method: 'GET',\n          redirect: 'manual',\n          signal: controller.signal,\n          headers: { 'User-Agent': 'RegulatoryPlatform-IntegrationProbe/1.0' },\n        })"
                    },
                    "startColumn": 27,
                    "startLine": 61
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Fetch the stored integration URL selected by the request.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/integration-test-connection/index.ts"
                  },
                  "region": {
                    "endColumn": 11,
                    "endLine": 66,
                    "snippet": {
                      "text": "fetch(conn.base_url, {\n          method: 'GET',\n          redirect: 'manual',\n          signal: controller.signal,\n          headers: { 'User-Agent': 'RegulatoryPlatform-IntegrationProbe/1.0' },\n        })"
                    },
                    "startColumn": 27,
                    "startLine": 61
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Others can send messages or use service credits through your app",
          "control_id": "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1",
          "control_ids": [
            "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1"
          ],
          "control_threat": "A caller can send messages in the owner's name, use credits or incur usage charges on the owner's connected service accounts, or make the app send requests to destinations the caller chooses.\n",
          "control_title": "Outbound effects stay within what the requester may do",
          "finding_family_key": "src/pages/settings/IntegrationSettings.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/integration-test-connection/index.ts"
                },
                "region": {
                  "endColumn": 11,
                  "endLine": 66,
                  "snippet": {
                    "text": "fetch(conn.base_url, {\n          method: 'GET',\n          redirect: 'manual',\n          signal: controller.signal,\n          headers: { 'User-Agent': 'RegulatoryPlatform-IntegrationProbe/1.0' },\n        })"
                  },
                  "startColumn": 27,
                  "startLine": 61
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "7ce027e60b7b3f356e224bf8ae6207b435e6079c7ba85151c603b4b11a4dcd5b",
            "lovable/astOperation/v1": "a16e43e5afda16e031e2420de2a3ddf52a8e688708bfca9c00e722f4d9c067b8",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "5e275e5c5c250c0fc66719de890e2b46d6b090c2e6be825b6b6918724b98c0e9",
            "lovable/previousFindingRecheck/v1": "lov_finding_87de987b5600a41b",
            "lovable/previousScanIdentity/v1": "lov_finding_87de987b5600a41b",
            "lovable/primaryLocation/v1": "1e32a6fadd24e3953e74480202ab4b594374abfc51477bd492aee433c0ed1cdd",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "integration-test-connection",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_8843c8f3bfaad7b5",
        "category": "access_control",
        "name": "Someone with a support file link can keep access after removal",
        "description": "Someone with an old link can open a support attachment for five minutes after support access is removed, so private support files remain exposed.",
        "details": "Entry: A support user can select an attachment from a ticket to open it; the storage.objects policy named \"support attachments read\" allows current support staff or the ticket requester to obtain the link.\nOperation: Create a signed link for the support attachment with a 300-second lifetime; later access through that link no longer checks whether the user remains support staff.\nImpact: The 300-second signed URL created at operation:1 for a private support attachment is opened directly at impact:1 without re-checking the storage policy \"support attachments read\", which gates the file on support_is_staff or ticket-requester ownership. The capability therefore keeps serving the file after that grant is withdrawn.\n\nLocation: support attachment signed links",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "A support user can select an attachment from a ticket to open it; the storage.objects policy named \"support attachments read\" allows current support staff or the ticket requester to obtain the link.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/support/SupportCenter.tsx"
                  },
                  "region": {
                    "startColumn": 31,
                    "startLine": 232
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260825070254_f571dabe-ad9f-4dbe-b82c-7474fc713d9b.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 3
                  }
                }
              }
            ],
            "impact": "The 300-second signed URL created at operation:1 for a private support attachment is opened directly at impact:1 without re-checking the storage policy \"support attachments read\", which gates the file on support_is_staff or ticket-requester ownership. The capability therefore keeps serving the file after that grant is withdrawn.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/support/SupportCenter.tsx"
                  },
                  "region": {
                    "endColumn": 106,
                    "endLine": 130,
                    "snippet": {
                      "text": "supabase.storage.from('support-attachments').createSignedUrl(path, 300)"
                    },
                    "startColumn": 35,
                    "startLine": 130
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/support/SupportCenter.tsx"
                  },
                  "region": {
                    "endColumn": 55,
                    "endLine": 132,
                    "snippet": {
                      "text": "window.open(data.signedUrl, '_blank', 'noopener');"
                    },
                    "startColumn": 5,
                    "startLine": 132
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Create a signed link for the support attachment with a 300-second lifetime; later access through that link no longer checks whether the user remains support staff.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/support/SupportCenter.tsx"
                  },
                  "region": {
                    "endColumn": 106,
                    "endLine": 130,
                    "snippet": {
                      "text": "supabase.storage.from('support-attachments').createSignedUrl(path, 300)"
                    },
                    "startColumn": 35,
                    "startLine": 130
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Removed collaborators keep their access",
          "control_id": "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1",
          "control_ids": [
            "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1"
          ],
          "control_threat": "A removed collaborator keeps access to the resource.\n",
          "control_title": "Removing access takes effect immediately",
          "finding_family_key": "src/pages/support/SupportCenter.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "openAttachment",
                  "kind": "function",
                  "name": "openAttachment"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/pages/support/SupportCenter.tsx"
                },
                "region": {
                  "endColumn": 106,
                  "endLine": 130,
                  "snippet": {
                    "text": "supabase.storage.from('support-attachments').createSignedUrl(path, 300)"
                  },
                  "startColumn": 35,
                  "startLine": 130
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "b4dfc5a85076dd9678f42f6b84d94579143510e2a1099926f186eb1a2002a66a",
            "lovable/astImpact/v1": "2fa4bdae2bdb82accf9cfff207b2da0028b42d3054dc8fcb65d9f9b58d494cac",
            "lovable/astImpactContext/v1": "b4dfc5a85076dd9678f42f6b84d94579143510e2a1099926f186eb1a2002a66a",
            "lovable/astImpactSymbol/v1": "c67dedbcb4eac18302f2fbf1d06fa5406e0899248411fc69b2fd655751dae404",
            "lovable/astLocation/v1": "17b0106a5054b0cbd7ec61adf028cc4ea62886160e6c6797977e88a4b07244ae",
            "lovable/astOperation/v1": "db37a753c54657909cde3d0ab1741f50232f3bbd07f92a613c312939abd08785",
            "lovable/astSymbol/v1": "c67dedbcb4eac18302f2fbf1d06fa5406e0899248411fc69b2fd655751dae404",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "3d75771403f6dc46d3b43511447fb16f0764970a17614e1711eeab5eb4b77523",
            "lovable/logicalLocation/v1": "55495a009f22fb83e5beb29aad80f6e029c220cbbb691cd9ae70ffb9eddf9b42",
            "lovable/primaryLocation/v1": "3c1f21c4898e51632b8c77fbfa3adb95ded176b07e12c43093381864b20e05f0",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "support attachment signed links",
          "subject_kind": "project"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_944aaad94b1b88e1",
        "category": "access_control",
        "name": "Read access permits acknowledgement creation",
        "description": "A caller with read access to an application can trigger a service-role write to its acknowledgement without authorization for that mutation.",
        "details": "Entry: supabase/functions/application-acknowledgement/index.ts accepts a verified signed-in caller, then uses can_read_application(user, applicationId) as its only per-application authorization check; it does not check write authority.\nOperation: admin.rpc(\"ensure_submission_acknowledgement\", ...) creates an acknowledgement for the request-selected existing application\nImpact: The SECURITY DEFINER RPC invoked at index.ts:245 executes the INSERT into public.application_acknowledgements at migration 20260807125000 line 146 under service-role ownership, creating a durable acknowledgement row for the request-named application.\n\nLocation: supabase/functions/application-acknowledgement/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:03:14.434020681Z",
        "metadata": {
          "attack_path": {
            "entry": "supabase/functions/application-acknowledgement/index.ts accepts a verified signed-in caller, then uses can_read_application(user, applicationId) as its only per-application authorization check; it does not check write authority.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/application-acknowledgement/index.ts"
                  },
                  "region": {
                    "startColumn": 18,
                    "startLine": 165
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/application-acknowledgement/index.ts"
                  },
                  "region": {
                    "startColumn": 37,
                    "startLine": 181
                  }
                }
              }
            ],
            "impact": "The SECURITY DEFINER RPC invoked at index.ts:245 executes the INSERT into public.application_acknowledgements at migration 20260807125000 line 146 under service-role ownership, creating a durable acknowledgement row for the request-named application.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/application-acknowledgement/index.ts"
                  },
                  "region": {
                    "endColumn": 19,
                    "endLine": 252,
                    "snippet": {
                      "text": "const { data: ensured, error: ensureErr } = await admin.rpc(\"ensure_submission_acknowledgement\", {\n        _application_id: applicationId,\n        _ack_text: (app as any).ack_text ?? null,\n        _applicant_name: applicantName,\n        _applicant_email: applicantEmail,\n        _entity_name: entityName,\n        _is_resubmission: isResubmission,\n      } as never);"
                    },
                    "startColumn": 7,
                    "startLine": 245
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260807125000_6775b212-49e2-45bb-ae6d-b65283cc3afe.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 146
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "admin.rpc(\"ensure_submission_acknowledgement\", ...) creates an acknowledgement for the request-selected existing application",
            "operation_kind": "assignment",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/application-acknowledgement/index.ts"
                  },
                  "region": {
                    "endColumn": 19,
                    "endLine": 252,
                    "snippet": {
                      "text": "const { data: ensured, error: ensureErr } = await admin.rpc(\"ensure_submission_acknowledgement\", {\n        _application_id: applicationId,\n        _ack_text: (app as any).ack_text ?? null,\n        _applicant_name: applicantName,\n        _applicant_email: applicantEmail,\n        _entity_name: entityName,\n        _is_resubmission: isResubmission,\n      } as never);"
                    },
                    "startColumn": 7,
                    "startLine": 245
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/functions/application-acknowledgement/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/application-acknowledgement/index.ts"
                },
                "region": {
                  "endColumn": 19,
                  "endLine": 252,
                  "snippet": {
                    "text": "const { data: ensured, error: ensureErr } = await admin.rpc(\"ensure_submission_acknowledgement\", {\n        _application_id: applicationId,\n        _ack_text: (app as any).ack_text ?? null,\n        _applicant_name: applicantName,\n        _applicant_email: applicantEmail,\n        _entity_name: entityName,\n        _is_resubmission: isResubmission,\n      } as never);"
                  },
                  "startColumn": 7,
                  "startLine": 245
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astOperation/v1": "c10d9a8d25ccab3257350eb79d02c79378be907372d82a06ec0be6c8b91229c8",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "ba3479b191875842aae2d425387813f9d8b0e1a0a92b9b8438a4aa33836e08d0",
            "lovable/previousFindingRecheck/v1": "lov_finding_944aaad94b1b88e1",
            "lovable/previousScanIdentity/v1": "lov_finding_944aaad94b1b88e1",
            "lovable/primaryLocation/v1": "b9f598425728b80d426592c07598ea3a130d25a8c8947a76191e3982dd194b69",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/application-acknowledgement/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_959075d461c24b4f",
        "category": "access_control",
        "name": "A deactivated committee member can still read committee votes",
        "description": "A deactivated committee member can still read every vote in their committee, so confidential decisions remain visible after their access is withdrawn.",
        "details": "Entry: A former committee member can run the app's vote query for their committee after an administrator calls fp_committee_member_set_active to set that member inactive; authenticated users have SELECT privileges on the vote table.\nOperation: The client selects vote rows, and the applicable read policy checks committee membership by user ID without requiring the member to remain active.\nImpact: The vote read policy gates on stored membership only; the deactivated member's session still satisfies it, so select('*') returns vote, justification, weight and member rows for the whole committee.\n\nLocation: fp_committee_votes reads after member deactivation",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:50:25.94455264Z",
        "metadata": {
          "attack_path": {
            "entry": "A former committee member can run the app's vote query for their committee after an administrator calls fp_committee_member_set_active to set that member inactive; authenticated users have SELECT privileges on the vote table.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/fpa/FpaCommittee.tsx"
                  },
                  "region": {
                    "endColumn": 18,
                    "endLine": 455,
                    "startColumn": 9,
                    "startLine": 453
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260702122852_2fc807d2-6356-486b-a197-83c9f14f19bc.sql"
                  },
                  "region": {
                    "endColumn": 84,
                    "endLine": 213,
                    "startColumn": 1,
                    "startLine": 213
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260820151329_6250f2e3-81ea-4c19-9e55-c28e45c21f75.sql"
                  },
                  "region": {
                    "endColumn": 49,
                    "endLine": 300,
                    "startColumn": 3,
                    "startLine": 299
                  }
                }
              }
            ],
            "impact": "The vote read policy gates on stored membership only; the deactivated member's session still satisfies it, so select('*') returns vote, justification, weight and member rows for the whole committee.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/fpa/FpaCommittee.tsx"
                  },
                  "region": {
                    "endColumn": 51,
                    "endLine": 457,
                    "snippet": {
                      "text": "(supabase as any)\n        .from('fp_committee_votes')\n        .select('*')\n        .eq('committee_id', selectedCommitteeId)\n        .eq('assessment_id', selectedAssessmentId)"
                    },
                    "startColumn": 37,
                    "startLine": 453
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260721134624_580a5cde-b8ea-400d-b7cc-c17fb4301b1d.sql"
                  },
                  "region": {
                    "endLine": 318,
                    "startColumn": 1,
                    "startLine": 311
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "The client selects vote rows, and the applicable read policy checks committee membership by user ID without requiring the member to remain active.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/fpa/FpaCommittee.tsx"
                  },
                  "region": {
                    "endColumn": 51,
                    "endLine": 457,
                    "snippet": {
                      "text": "(supabase as any)\n        .from('fp_committee_votes')\n        .select('*')\n        .eq('committee_id', selectedCommitteeId)\n        .eq('assessment_id', selectedAssessmentId)"
                    },
                    "startColumn": 37,
                    "startLine": 453
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Removed collaborators keep their access",
          "control_id": "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1",
          "control_ids": [
            "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1"
          ],
          "control_threat": "A removed collaborator keeps access to the resource.\n",
          "control_title": "Removing access takes effect immediately",
          "finding_family_key": "src/pages/fpa/FpaCommittee.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "queryFn",
                  "kind": "method",
                  "name": "queryFn"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/pages/fpa/FpaCommittee.tsx"
                },
                "region": {
                  "endColumn": 51,
                  "endLine": 457,
                  "snippet": {
                    "text": "(supabase as any)\n        .from('fp_committee_votes')\n        .select('*')\n        .eq('committee_id', selectedCommitteeId)\n        .eq('assessment_id', selectedAssessmentId)"
                  },
                  "startColumn": 37,
                  "startLine": 453
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "df3fdc9ee8e2fcb15f53c0cfd3454a154408caf58f5eead76d6e7a7f953be3d0",
            "lovable/astLocation/v1": "5a2af898384ad548910b9660d22c42a18ddd804973c17fe37e97066d5c02c5ca",
            "lovable/astOperation/v1": "17eb12ec415862269fe2056ddccef8f217a2a9e7c98767fa443e62b8177829ac",
            "lovable/astSymbol/v1": "2e3172b7d4f652e62cb0d39c02cdd694fd09ccf0c62e1616bba0ef81eb6deb83",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "03c1e3dfd39255da7ce99f7d6c63187869753292d1c07918ec85f46d2b37974a",
            "lovable/logicalLocation/v1": "b64cb1b4e543997afe69bc39083c29db7fbd0cfb442aaa0f57f7fb8be792a3c2",
            "lovable/previousFindingRecheck/v1": "lov_finding_959075d461c24b4f",
            "lovable/previousScanIdentity/v1": "lov_finding_959075d461c24b4f",
            "lovable/primaryLocation/v1": "d2c36594fb1fc5b576e91137dd6635322999ba45f25e318d27306a610ca84aa1",
            "lovable/unconfirmedRescans/v1": "1",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "fp_committee_votes reads after member deactivation",
          "subject_kind": "project"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_9d75d5e9cc0ad5bb",
        "category": "access_control",
        "name": "Former entity members can still read return review comments",
        "description": "Any signed-in user who created a return can still read its review comments after losing entity access, so confidential review discussions remain visible.",
        "details": "Entry: The signed-in review screen queries comments for a selected return; the database read policy calls public.can_access_review_entity with the signed-in user's identity.\nOperation: public.can_access_review_entity returns true for a return's creator even when no current entity membership exists.\nImpact: useCollabReview selects durable review_comments rows; review_comments_select admits them solely through can_access_review_entity, whose 'return' branch honours returns_filed.created_by regardless of current entity membership.",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T10:41:48.368863101Z",
        "metadata": {
          "attack_path": {
            "entry": "The signed-in review screen queries comments for a selected return; the database read policy calls public.can_access_review_entity with the signed-in user's identity.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/hooks/useCollabReview.ts"
                  },
                  "region": {
                    "startColumn": 38,
                    "startLine": 131
                  }
                }
              }
            ],
            "impact": "useCollabReview selects durable review_comments rows; review_comments_select admits them solely through can_access_review_entity, whose 'return' branch honours returns_filed.created_by regardless of current entity membership.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/hooks/useCollabReview.ts"
                  },
                  "region": {
                    "endColumn": 46,
                    "endLine": 138,
                    "snippet": {
                      "text": "return (data ?? []) as ReviewComment[];"
                    },
                    "startColumn": 7,
                    "startLine": 138
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "public.can_access_review_entity returns true for a return's creator even when no current entity membership exists.",
            "operation_kind": "return",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "drizzle/migrations/0048_s16_institution_access_integrity_part1.sql"
                  },
                  "region": {
                    "endLine": 132,
                    "startColumn": 1,
                    "startLine": 77
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Removed collaborators keep their access",
          "control_id": "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1",
          "control_ids": [
            "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1"
          ],
          "control_threat": "A removed collaborator keeps access to the resource.\n",
          "control_title": "Removing access takes effect immediately",
          "finding_family_key": "src/hooks/useCollabReview.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "drizzle/migrations/0048_s16_institution_access_integrity_part1.sql"
                },
                "region": {
                  "endLine": 132,
                  "startColumn": 1,
                  "startLine": 77
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "08c5acc0d7590c0a3db584d7c028515342ce577c87327ab1bd88dd75435079ca",
            "lovable/astImpactContext/v1": "fff99fdee9ff9ff6eec415460785e8121f70fefa1892cb48a1c24444466bf977",
            "lovable/astImpactSymbol/v1": "2e3172b7d4f652e62cb0d39c02cdd694fd09ccf0c62e1616bba0ef81eb6deb83",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_9d75d5e9cc0ad5bb",
            "lovable/previousScanIdentity/v1": "lov_finding_9d75d5e9cc0ad5bb",
            "lovable/primaryLocation/v1": "d13e8c3a738b3586a9895d497ff114ac0964e23ddd9c52be4d1bd3c5e4b9b802",
            "lovable/unconfirmedRescans/v1": "1",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "",
          "subject_kind": "project"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_9f2ad000cb1f90f6",
        "category": "abusable_endpoints",
        "name": "Anyone can check which addresses completed verification",
        "description": "Anyone can check whether an address completed verification, so applicants' account activity can be exposed.",
        "details": "Entry: Anyone can submit an email with checkOnly enabled; the standard registration verification branch does not require a signed-in session or OTP code.\nOperation: The check-only response returns whether a private OTP record exists for the submitted email.\nImpact: Unauthenticated checkOnly returns the verified bit for any submitted email; that bit is only ever produced by passing the emailed-code comparison at the gate, and the caller supplies no code or credential.\n\nLocation: supabase/functions/verify-registration-otp/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T07:57:11.685790929Z",
        "metadata": {
          "attack_path": {
            "entry": "Anyone can submit an email with checkOnly enabled; the standard registration verification branch does not require a signed-in session or OTP code.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/verify-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 11,
                    "startLine": 30
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/verify-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 9,
                    "startLine": 35
                  }
                }
              }
            ],
            "impact": "Unauthenticated checkOnly returns the verified bit for any submitted email; that bit is only ever produced by passing the emailed-code comparison at the gate, and the caller supplies no code or credential.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/verify-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 10,
                    "endLine": 86,
                    "snippet": {
                      "text": "return new Response(JSON.stringify({ verified: !!verifiedRecords?.length }), {\n        status: 200,\n        headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n      });"
                    },
                    "startColumn": 7,
                    "startLine": 83
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "The check-only response returns whether a private OTP record exists for the submitted email.",
            "operation_kind": "return",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/verify-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 10,
                    "endLine": 86,
                    "snippet": {
                      "text": "return new Response(JSON.stringify({ verified: !!verifiedRecords?.length }), {\n        status: 200,\n        headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n      });"
                    },
                    "startColumn": 7,
                    "startLine": 83
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Private data can be read without checking who is asking",
          "control_id": "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1",
          "control_ids": [
            "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1"
          ],
          "control_threat": "An anonymous caller reads or changes another user's data through a handler.\n",
          "control_title": "Server handlers touching private data verify the caller",
          "finding_family_key": "supabase/functions/verify-registration-otp/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/verify-registration-otp/index.ts"
                },
                "region": {
                  "endColumn": 10,
                  "endLine": 86,
                  "snippet": {
                    "text": "return new Response(JSON.stringify({ verified: !!verifiedRecords?.length }), {\n        status: 200,\n        headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n      });"
                  },
                  "startColumn": 7,
                  "startLine": 83
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "42fd309427364554562c3107bd6f16505effe8d15279bf19c4c541acc6ae7a5d",
            "lovable/astOperation/v1": "6a9aebd1d027698d61a0771206b392c68dda21cb71a3011df6f37fe9af4e4d94",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "1b4579ff7a10efaa0da75b5a0937ab36c44ba4860db24cdc2c99e59840c173eb",
            "lovable/previousFindingRecheck/v1": "lov_finding_3be66aa1d4c9fb7f",
            "lovable/previousScanIdentity/v1": "lov_finding_3be66aa1d4c9fb7f",
            "lovable/primaryLocation/v1": "6b3309c3f02bcbf195cc57f72236f8875442b4c44bf7ad1ca1e9ef8af38e7541",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/verify-registration-otp/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "CLIENT_SIDE_AUTH",
        "internal_id": "lov_finding_a062cdc55bedaeeb",
        "category": "access_control",
        "name": "Any report creator can mark their own AI insights accepted",
        "description": "Any signed-in report creator can make their own AI findings appear accepted, so reviewers may rely on recommendations that were never independently reviewed.",
        "details": "Entry: A signed-in user with report_management.create can insert an AI insight directly; the insert policy does not constrain review_status or require a separate reviewer.\nOperation: A direct database INSERT can set a new insight's review_status to accepted.\nImpact: ai_insight_review durably writes review_status='accepted', reviewer_id and reviewed_at to ai_insights plus an action row; useAiInsights reads the row and AiInsightsHub renders the accepted badge, so a self-accepted insight appears reviewed.\n\nLocation: public.ai_insights",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:03:14.434020681Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in user with report_management.create can insert an AI insight directly; the insert policy does not constrain review_status or require a separate reviewer.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260807092214_dd3d72f8-4729-4395-8629-4b298895b2a8.sql"
                  },
                  "region": {
                    "endLine": 482,
                    "startColumn": 1,
                    "startLine": 480
                  }
                }
              }
            ],
            "impact": "ai_insight_review durably writes review_status='accepted', reviewer_id and reviewed_at to ai_insights plus an action row; useAiInsights reads the row and AiInsightsHub renders the accepted badge, so a self-accepted insight appears reviewed.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/hooks/useAiInsights.ts"
                  },
                  "region": {
                    "endColumn": 110,
                    "endLine": 38,
                    "snippet": {
                      "text": "supabase.from('ai_insights').select('*').order('generated_at', { ascending: false }).limit(200)"
                    },
                    "startColumn": 15,
                    "startLine": 38
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/analytics/AiInsightsHub.tsx"
                  },
                  "region": {
                    "endColumn": 15,
                    "endLine": 172,
                    "snippet": {
                      "text": "data.map((i) =\u003e (\n              \u003cCard key={i.id}\u003e\n                \u003cCardHeader className=\"pb-2\"\u003e\n                  \u003cCardTitle className=\"text-base flex flex-wrap items-center gap-2\"\u003e\n                    \u003cSparkles className=\"h-4 w-4 text-primary\" /\u003e\n                    {i.title}\n                    \u003cBadge variant=\"outline\" className={STATUS_TONE[i.review_status]}\u003e{i.review_status}\u003c/Badge\u003e\n                    \u003cBadge variant=\"outline\"\u003e{i.module?.replace(/_/g, ' ')}\u003c/Badge\u003e\n                    \u003cBadge variant={isLiveInsight(i.provider_state) ? 'outline' : 'destructive'}\u003e\n                      {i.provider_state}\n                    \u003c/Badge\u003e\n                    {i.confidence != null \u0026\u0026 (\n                      \u003cspan className=\"text-xs text-muted-foreground font-mono\"\u003e\n                        confidence {Number(i.confidence).toFixed(2)}\n                      \u003c/span\u003e\n                    )}\n                  \u003c/CardTitle\u003e\n                \u003c/CardHeader\u003e\n                \u003cCardContent className=\"space-y-3 text-sm\"\u003e\n                  {i.explanation \u0026\u0026 \u003cp\u003e{i.explanation}\u003c/p\u003e}\n                  {i.recommendation \u0026\u0026 (\n                    \u003cp className=\"text-muted-foreground\"\u003e\u003cstrong\u003eSuggested next step:\u003c/strong\u003e {i.recommendation}\u003c/p\u003e\n                  )}\n                  \u003cdiv\u003e\n                    \u003cdiv className=\"text-xs font-medium mb-1\"\u003eSource records\u003c/div\u003e\n                    \u003cSourceList insight={i} /\u003e\n                  \u003c/div\u003e\n                  \u003cdiv className=\"text-xs text-muted-foreground\"\u003e\n                    {i.provider ?? 'provider not configured'}{i.model ? ` · ${i.model}` : ''} ·{' '}\n                    {new Date(i.generated_at).toLocaleString()}\n                  \u003c/div\u003e\n                  {i.review_status === 'pending' ? (\n                    \u003cdiv className=\"space-y-2\"\u003e\n                      \u003cLabel htmlFor={`j-${i.id}`}\u003eDecision justification (min 10 characters)\u003c/Label\u003e\n                      \u003cTextarea id={`j-${i.id}`} rows={2}\n                        value={justification[i.id] ?? ''}\n                        onChange={(e) =\u003e setJustification((p) =\u003e ({ ...p, [i.id]: e.target.value }))} /\u003e\n                      \u003cdiv className=\"flex gap-2\"\u003e\n                        \u003cButton size=\"sm\" data-rbac=\"ai_management.approve\" onClick={() =\u003e act(i, 'accept')}\u003eAccept\u003c/Button\u003e\n                        \u003cButton size=\"sm\" variant=\"outline\" data-rbac=\"ai_management.approve\" onClick={() =\u003e act(i, 'reject')}\u003eReject\u003c/Button\u003e\n                        \u003cButton size=\"sm\" variant=\"outline\" data-rbac=\"ai_management.approve\" onClick={() =\u003e act(i, 'escalate')}\u003eEscalate\u003c/Button\u003e\n                      \u003c/div\u003e\n                    \u003c/div\u003e\n                  ) : (\n                    \u003cp className=\"text-xs text-muted-foreground\"\u003e\n                      Reviewed {i.reviewed_at ? new Date(i.reviewed_at).toLocaleString() : ''}\n                    \u003c/p\u003e\n                  )}\n                \u003c/CardContent\u003e\n              \u003c/Card\u003e\n            ))"
                    },
                    "startColumn": 14,
                    "startLine": 122
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "A direct database INSERT can set a new insight's review_status to accepted.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260807092214_dd3d72f8-4729-4395-8629-4b298895b2a8.sql"
                  },
                  "region": {
                    "endLine": 475,
                    "startColumn": 1,
                    "startLine": 475
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Users can award themselves a role, money, or a win",
          "control_id": "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1",
          "control_ids": [
            "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1"
          ],
          "control_threat": "The caller supplies the answer and the server records it, so a user awards themselves privilege, money, or a win.\n",
          "control_title": "Decisions that grant value or privilege derive from server state",
          "finding_family_key": "supabase/migrations/20260807092214_dd3d72f8-4729-4395-8629-4b298895b2a8.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260807092214_dd3d72f8-4729-4395-8629-4b298895b2a8.sql"
                },
                "region": {
                  "endLine": 475,
                  "startColumn": 1,
                  "startLine": 475
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_a062cdc55bedaeeb",
            "lovable/previousScanIdentity/v1": "lov_finding_a062cdc55bedaeeb",
            "lovable/primaryLocation/v1": "ef2909d1a2d3ca0ce00f02386b31e05174583b3a72c6ae66fc7d47204d12ba46",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "public.ai_insights",
          "subject_kind": "object"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_a2c71b73731d5178",
        "category": "access_control",
        "name": "Anyone can exhaust another person's email verification attempts",
        "description": "Anyone can exhaust another person's email verification attempts, so that person may be blocked from finishing sign-up.",
        "details": "Entry: A visitor submits an email and an incorrect verification code for the registration purpose; this path does not require a signed-in session.\nOperation: The privileged client increments the attempt counter on the latest pending OTP record selected by the request-provided email.\nImpact: The service-role client durably increments attempts on the caller-named email's latest pending row before the hash comparison, and the max_attempts guard then refuses the owner's correct code.\n\nLocation: supabase/functions/verify-registration-otp",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:03:14.434020681Z",
        "metadata": {
          "attack_path": {
            "entry": "A visitor submits an email and an incorrect verification code for the registration purpose; this path does not require a signed-in session.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/verify-registration-otp/index.ts"
                  },
                  "region": {
                    "endLine": 58,
                    "startColumn": 5,
                    "startLine": 30
                  }
                }
              }
            ],
            "impact": "The service-role client durably increments attempts on the caller-named email's latest pending row before the hash comparison, and the max_attempts guard then refuses the owner's correct code.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/verify-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 24,
                    "endLine": 122,
                    "snippet": {
                      "text": "supabaseAdmin\n      .from(\"otp_verifications\")\n      .update({ attempts: otp.attempts + 1 })\n      .eq(\"id\", otp.id)"
                    },
                    "startColumn": 11,
                    "startLine": 119
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/verify-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 6,
                    "endLine": 116,
                    "snippet": {
                      "text": "if (otp.attempts \u003e= otp.max_attempts) {\n      return new Response(\n        JSON.stringify({ error: \"Maximum verification attempts exceeded. Please request a new code.\" }),\n        { status: 200, headers: { ...corsHeaders, \"Content-Type\": \"application/json\" } }\n      );\n    }"
                    },
                    "startColumn": 5,
                    "startLine": 111
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "The privileged client increments the attempt counter on the latest pending OTP record selected by the request-provided email.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/verify-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 24,
                    "endLine": 122,
                    "snippet": {
                      "text": "supabaseAdmin\n      .from(\"otp_verifications\")\n      .update({ attempts: otp.attempts + 1 })\n      .eq(\"id\", otp.id)"
                    },
                    "startColumn": 11,
                    "startLine": 119
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/functions/verify-registration-otp/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/verify-registration-otp/index.ts"
                },
                "region": {
                  "endColumn": 24,
                  "endLine": 122,
                  "snippet": {
                    "text": "supabaseAdmin\n      .from(\"otp_verifications\")\n      .update({ attempts: otp.attempts + 1 })\n      .eq(\"id\", otp.id)"
                  },
                  "startColumn": 11,
                  "startLine": 119
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "162bd39ca82247825620434cc64efe8a36a1e646e4fb4a4e0ac2118b6478c90d",
            "lovable/astOperation/v1": "c28503709774ddf188a0fc8aa9942c13d39e01622bcc8daa6c51d7ad8bd88192",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "06a50285f465f3e846cbb69948a7ace661e1391ef85932c470153bfe7a29426e",
            "lovable/previousFindingRecheck/v1": "lov_finding_a2c71b73731d5178",
            "lovable/previousScanIdentity/v1": "lov_finding_a2c71b73731d5178",
            "lovable/primaryLocation/v1": "78f66bcb484acb161256d86082505b5c36f15db0db3fe20fb87a78de7dd87f64",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/verify-registration-otp",
          "subject_kind": "function"
        }
      },
      {
        "id": "CLIENT_SIDE_AUTH",
        "internal_id": "lov_finding_a436184bf399ba14",
        "category": "access_control",
        "name": "Any workspace member with edit access can approve their own assessment",
        "description": "Any workspace member with assessment edit access can approve their own assessment, so regulatory decisions can bypass independent review.",
        "details": "Entry: A signed-in staff member with prudential edit or workflow-action permission can update an assessment row directly; the table policy allows these writers to set approval status and approver fields without invoking the guarded transition routine.\nOperation: Directly update the assessment status to approved and set the approval metadata through the exposed table write path.\nImpact: Table grant plus prudential_assessments_update policy (edit/workflow_action) allow a direct row UPDATE with no column restriction. The author-cannot-approve rule exists only inside prudential_assessment_transition; the finalise trigger checks only component ratings, so a direct UPDATE durably writes status='approved', approved_by and approved_at, which the assessments hook then reads.\n\nLocation: public.prudential_assessments",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T07:57:11.685790929Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in staff member with prudential edit or workflow-action permission can update an assessment row directly; the table policy allows these writers to set approval status and approver fields without invoking the guarded transition routine.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260721134322_6ceea271-7e8d-461a-a620-9538b7df2b88.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 105
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260721134322_6ceea271-7e8d-461a-a620-9538b7df2b88.sql"
                  },
                  "region": {
                    "endLine": 115,
                    "startColumn": 1,
                    "startLine": 105
                  }
                }
              }
            ],
            "impact": "Table grant plus prudential_assessments_update policy (edit/workflow_action) allow a direct row UPDATE with no column restriction. The author-cannot-approve rule exists only inside prudential_assessment_transition; the finalise trigger checks only component ratings, so a direct UPDATE durably writes status='approved', approved_by and approved_at, which the assessments hook then reads.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260705092619_662ddd18-27d2-43cb-95d7-9883d6b20647.sql"
                  },
                  "region": {
                    "endLine": 70,
                    "startColumn": 1,
                    "startLine": 70
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/hooks/usePrudentialSupervision.ts"
                  },
                  "region": {
                    "endColumn": 102,
                    "endLine": 412,
                    "snippet": {
                      "text": "sb.from('prudential_assessments').select('*').order('created_at', { ascending: false })"
                    },
                    "startColumn": 15,
                    "startLine": 412
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Directly update the assessment status to approved and set the approval metadata through the exposed table write path.",
            "operation_kind": "update",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260705092619_662ddd18-27d2-43cb-95d7-9883d6b20647.sql"
                  },
                  "region": {
                    "endLine": 70,
                    "startColumn": 1,
                    "startLine": 70
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Users can award themselves a role, money, or a win",
          "control_id": "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1",
          "control_ids": [
            "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1"
          ],
          "control_threat": "The caller supplies the answer and the server records it, so a user awards themselves privilege, money, or a win.\n",
          "control_title": "Decisions that grant value or privilege derive from server state",
          "finding_family_key": "supabase/migrations/20260721134322_6ceea271-7e8d-461a-a620-9538b7df2b88.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260705092619_662ddd18-27d2-43cb-95d7-9883d6b20647.sql"
                },
                "region": {
                  "endLine": 70,
                  "startColumn": 1,
                  "startLine": 70
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_a436184bf399ba14",
            "lovable/previousScanIdentity/v1": "lov_finding_a436184bf399ba14",
            "lovable/primaryLocation/v1": "45c910f1981f09794011cd16ea973bdd28c61b1add8e682457857da015734133",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "public.prudential_assessments",
          "subject_kind": "object"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_a540136d0733e8d3",
        "category": "access_control",
        "name": "Anyone can probe registration-code activity",
        "description": "Anyone can learn whether another person's email has reached the registration-code limit, so they can infer private account activity.",
        "details": "Entry: A public request supplies an email, channel, and purpose; the function uses those values to look up existing OTP records.\nOperation: Count existing OTP records for the request-supplied email, channel, and purpose using the privileged client.\nImpact: The privileged service-role read filters otp_verifications on the request-named user_email and the distinct over-limit branch discloses that address's recent code activity, bypassing the owner-only policy and the login_2fa session gate.\n\nLocation: supabase/functions/send-registration-otp/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "A public request supplies an email, channel, and purpose; the function uses those values to look up existing OTP records.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 41
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 43
                  }
                }
              }
            ],
            "impact": "The privileged service-role read filters otp_verifications on the request-named user_email and the distinct over-limit branch discloses that address's recent code activity, bypassing the owner-only policy and the login_2fa session gate.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 6,
                    "endLine": 87,
                    "snippet": {
                      "text": "if ((count || 0) \u003e= 5) {\n      return new Response(\n        JSON.stringify({ error: \"Too many OTP requests. Please try again later.\" }),\n        {\n          status: 200,\n          headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n        }\n      );\n    }"
                    },
                    "startColumn": 5,
                    "startLine": 79
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 86,
                    "snippet": {
                      "text": "return new Response(\n        JSON.stringify({ error: \"Too many OTP requests. Please try again later.\" }),\n        {\n          status: 200,\n          headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n        }\n      );"
                    },
                    "startColumn": 7,
                    "startLine": 80
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Count existing OTP records for the request-supplied email, channel, and purpose using the privileged client.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 37,
                    "endLine": 77,
                    "snippet": {
                      "text": "supabaseAdmin\n      .from(\"otp_verifications\")\n      .select(\"id\", { count: \"exact\", head: true })\n      .eq(\"user_email\", email)\n      .eq(\"channel\", channel)\n      .eq(\"purpose\", purpose)\n      .gte(\"created_at\", oneHourAgo)"
                    },
                    "startColumn": 29,
                    "startLine": 71
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
            "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/functions/send-registration-otp/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/send-registration-otp/index.ts"
                },
                "region": {
                  "endColumn": 37,
                  "endLine": 77,
                  "snippet": {
                    "text": "supabaseAdmin\n      .from(\"otp_verifications\")\n      .select(\"id\", { count: \"exact\", head: true })\n      .eq(\"user_email\", email)\n      .eq(\"channel\", channel)\n      .eq(\"purpose\", purpose)\n      .gte(\"created_at\", oneHourAgo)"
                  },
                  "startColumn": 29,
                  "startLine": 71
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astOperation/v1": "08f3f3a63ae0baddcde9bccde2ea5bb8bcbd9d7c1e13e1383b1bf142b22e8fdc",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "10cb8523b2df1e435f707f46c39695eb17cdd915af45102d5cd4f63b0d2fb45e",
            "lovable/primaryLocation/v1": "561014061a4e6708e08ea2bbba22ea0dc38704db25d2fd2b5412062a88daab09",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/send-registration-otp/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_a86c646645861205_7cfd21ce",
        "category": "access_control",
        "name": "Any signed-in user can see another application's entity link",
        "description": "Any signed-in user who knows an application's identifier can retrieve the internal entity identifiers linked to it, so ownership relationships of other applications are disclosed.",
        "details": "Entry: Any authenticated account can call this privileged routine directly because execution is granted to the authenticated role.\nOperation: Return entity identifiers selected from a requested application's stored data and linked profile without checking whether the caller may access that application.\nImpact: The captured live definition of public.portal_application_entity_ids(uuid) is SECURITY DEFINER, bypasses RLS, has no auth.uid() reference, and returns entity_id values read from public.applications, public.profiles, public.licenses and public.licensees for a caller-supplied application id, disclosing ownership linkage that can_read_application restricts.\n\nLocation: public.portal_application_entity_ids(uuid)",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T07:57:11.685790929Z",
        "metadata": {
          "attack_path": {
            "entry": "Any authenticated account can call this privileged routine directly because execution is granted to the authenticated role.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260617093843_dc0ae1b8-ee6d-431e-836a-a0d68846057a.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 470
                  }
                }
              }
            ],
            "impact": "The captured live definition of public.portal_application_entity_ids(uuid) is SECURITY DEFINER, bypasses RLS, has no auth.uid() reference, and returns entity_id values read from public.applications, public.profiles, public.licenses and public.licensees for a caller-supplied application id, disclosing ownership linkage that can_read_application restricts.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260617093843_dc0ae1b8-ee6d-431e-836a-a0d68846057a.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 73
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Return entity identifiers selected from a requested application's stored data and linked profile without checking whether the caller may access that application.",
            "operation_kind": "return",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260617093843_dc0ae1b8-ee6d-431e-836a-a0d68846057a.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 73
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/migrations/20260617093843_dc0ae1b8-ee6d-431e-836a-a0d68846057a.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260617093843_dc0ae1b8-ee6d-431e-836a-a0d68846057a.sql"
                },
                "region": {
                  "startColumn": 3,
                  "startLine": 73
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_a86c646645861205_7cfd21ce",
            "lovable/previousScanIdentity/v1": "lov_finding_a86c646645861205_7cfd21ce",
            "lovable/primaryLocation/v1": "f85b6f50a633c05f760e586b0a09b863a7c8c73998c3fbdffe1cc9d765dc7350",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "public.portal_application_entity_ids(uuid)",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_a86c646645861205_bd2decd5",
        "category": "access_control",
        "name": "Any signed-in user can see another license's entity link",
        "description": "Any signed-in user who knows a licence's identifier can retrieve the internal entity identifiers linked to it, so ownership relationships of other licences are disclosed.",
        "details": "Entry: Any authenticated account can call this privileged routine directly because execution is granted to the authenticated role.\nOperation: Return entity identifiers selected from a requested license and its linked application without checking whether the caller may access that license.\nImpact: The captured live definition of public.portal_license_entity_ids(uuid) is SECURITY DEFINER, bypasses RLS, has no auth.uid() reference, and returns entity_id values read from public.licensees, public.licenses and public.profiles (plus the linked application) for a caller-supplied licence id, disclosing linkage that licensees_read restricts.\n\nLocation: public.portal_license_entity_ids(uuid)",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T07:57:11.685790929Z",
        "metadata": {
          "attack_path": {
            "entry": "Any authenticated account can call this privileged routine directly because execution is granted to the authenticated role.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260617093843_dc0ae1b8-ee6d-431e-836a-a0d68846057a.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 473
                  }
                }
              }
            ],
            "impact": "The captured live definition of public.portal_license_entity_ids(uuid) is SECURITY DEFINER, bypasses RLS, has no auth.uid() reference, and returns entity_id values read from public.licensees, public.licenses and public.profiles (plus the linked application) for a caller-supplied licence id, disclosing linkage that licensees_read restricts.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260617093843_dc0ae1b8-ee6d-431e-836a-a0d68846057a.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 160
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Return entity identifiers selected from a requested license and its linked application without checking whether the caller may access that license.",
            "operation_kind": "return",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260617093843_dc0ae1b8-ee6d-431e-836a-a0d68846057a.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 160
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/migrations/20260617093843_dc0ae1b8-ee6d-431e-836a-a0d68846057a.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260617093843_dc0ae1b8-ee6d-431e-836a-a0d68846057a.sql"
                },
                "region": {
                  "startColumn": 3,
                  "startLine": 160
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_a86c646645861205_bd2decd5",
            "lovable/previousScanIdentity/v1": "lov_finding_a86c646645861205_bd2decd5",
            "lovable/primaryLocation/v1": "36acef823733d666829738f75e27123caf4f9ecfda689080a78238aa0b0aa3dd",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "public.portal_license_entity_ids(uuid)",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_a902f72b8c0650ee",
        "category": "access_control",
        "name": "Signed-in users can trigger others’ notifications",
        "description": "Any signed-in user can prompt the notification feature to message people about another user’s records, so recipients may receive unwanted or misleading emails.",
        "details": "Entry: A signed-in user can pass the claims check and supply an event key and entity identifier in the request body; the privileged dispatcher resolves recipients and sends email without checking the user’s authority over that record.\nOperation: Dispatch an email through the privileged notification service using recipients resolved for the requested event and entity.\nImpact: Recipients resolved from caller-supplied payload keys reach the email branch, which invokes send-notification for the resolved address and inserts durable notifications and dispatch-log rows for that user.\n\nLocation: supabase/functions/dispatch-notification-event/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T14:11:51.492248132Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in user can pass the claims check and supply an event key and entity identifier in the request body; the privileged dispatcher resolves recipients and sends email without checking the user’s authority over that record.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "startColumn": 32,
                    "startLine": 1073
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "startColumn": 11,
                    "startLine": 1089
                  }
                }
              }
            ],
            "impact": "Recipients resolved from caller-supplied payload keys reach the email branch, which invokes send-notification for the resolved address and inserts durable notifications and dispatch-log rows for that user.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "endColumn": 17,
                    "endLine": 1675,
                    "snippet": {
                      "text": "admin.functions.invoke(\"send-notification\", {\n                body: {\n                  type: \"email\",\n                  to: email,\n                  subject: emailSubject,\n                  body: emailBody,\n                  html: emailHtml,\n                  dispatch_log_id: logId,\n                },\n              })"
                    },
                    "startColumn": 21,
                    "startLine": 1666
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "endColumn": 43,
                    "endLine": 1714,
                    "snippet": {
                      "text": "const { data: emailRow } = await admin.from(\"notifications\").insert({\n              user_id: isDirectEmail ? null : userId,\n              title: emailSubject,\n              message: emailBody,\n              preview: buildPreview(emailBody),\n              type: dispatchCfg.cfg.notification_type || \"info\",\n              entity_type: entity_type || null,\n              entity_id: entity_id || null,\n              source_reference: sourceReference || null,\n              source_route: sourceRoute,\n              channel: \"email\",\n              status: \"unread\",\n              delivery_status: \"queued\",\n              event_key,\n              dedupe_key: `${dedupeKey}|email`,\n              severity,\n              category,\n              module,\n              system_required: pref?.system_required === true,\n              template_id: templateIdFor(\"email\"),\n              template_version: templateVersionFor(\"email\"),\n              metadata: { event_key: dispatchCfg.eventKey, recipient_email: email },\n            }).select(\"id\").maybeSingle();"
                    },
                    "startColumn": 13,
                    "startLine": 1692
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Dispatch an email through the privileged notification service using recipients resolved for the requested event and entity.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/dispatch-notification-event/index.ts"
                  },
                  "region": {
                    "endColumn": 17,
                    "endLine": 1675,
                    "snippet": {
                      "text": "admin.functions.invoke(\"send-notification\", {\n                body: {\n                  type: \"email\",\n                  to: email,\n                  subject: emailSubject,\n                  body: emailBody,\n                  html: emailHtml,\n                  dispatch_log_id: logId,\n                },\n              })"
                    },
                    "startColumn": 21,
                    "startLine": 1666
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/functions/dispatch-notification-event/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/dispatch-notification-event/index.ts"
                },
                "region": {
                  "endColumn": 17,
                  "endLine": 1675,
                  "snippet": {
                    "text": "admin.functions.invoke(\"send-notification\", {\n                body: {\n                  type: \"email\",\n                  to: email,\n                  subject: emailSubject,\n                  body: emailBody,\n                  html: emailHtml,\n                  dispatch_log_id: logId,\n                },\n              })"
                  },
                  "startColumn": 21,
                  "startLine": 1666
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astOperation/v1": "20efb8218c79ce44f21910c2c0cf1d6ecf1f900b0a92d8c4cd854e15969a67c4",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "7b7731694fbcbea20e359b7bb96204771a9a85dd701a0eb474829473910ad28d",
            "lovable/previousFindingRecheck/v1": "lov_finding_a902f72b8c0650ee",
            "lovable/previousScanIdentity/v1": "lov_finding_a902f72b8c0650ee",
            "lovable/primaryLocation/v1": "b71b03dbc54802d56e6ee628778fb0629605543af12e2ed101d18f7f59e5c368",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/dispatch-notification-event/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "INPUT_VALIDATION",
        "internal_id": "lov_finding_ac6805fbd75749e1",
        "category": "unsafe_input",
        "name": "A settings editor can run code through master-data removal",
        "description": "A settings editor can run code in another editor’s browser through master-data removal, so their signed-in session and records can be exposed or changed.",
        "details": "Entry: A settings editor enters and saves a master-data name; another editor opens the removal confirmation for that saved entry.\nOperation: SweetAlert renders the master-data removal confirmation using the saved name as HTML.\nImpact: The name is durably stored through the master-data upsert mutations and re-emitted unescaped into Swal.fire html, so attacker markup executes in the browser of the editor who opens the deletion confirmation rather than only in the writer's request/response.\n\nLocation: MasterConfiguration deletion confirmation",
        "level": "error",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "A settings editor enters and saves a master-data name; another editor opens the removal confirmation for that saved entry.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterConfiguration.tsx"
                  },
                  "region": {
                    "endColumn": 87,
                    "endLine": 329,
                    "startColumn": 19,
                    "startLine": 329
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterConfiguration.tsx"
                  },
                  "region": {
                    "endColumn": 108,
                    "endLine": 175,
                    "startColumn": 77,
                    "startLine": 175
                  }
                }
              }
            ],
            "impact": "The name is durably stored through the master-data upsert mutations and re-emitted unescaped into Swal.fire html, so attacker markup executes in the browser of the editor who opens the deletion confirmation rather than only in the writer's request/response.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterConfiguration.tsx"
                  },
                  "region": {
                    "endColumn": 7,
                    "endLine": 131,
                    "snippet": {
                      "text": "Swal.fire({\n      title: `Delete ${singular[entity]}?`,\n      html: `\u003cdiv style=\"text-align:left\"\u003e\u003cb\u003e${name}\u003c/b\u003e will be permanently removed.\u003cbr/\u003e\u003cbr/\u003eThis action cannot be undone.\u003c/div\u003e`,\n      icon: 'warning',\n      showCancelButton: true,\n      confirmButtonText: 'Yes, delete',\n      cancelButtonText: 'Cancel',\n      confirmButtonColor: 'hsl(0 84% 60%)',\n      focusCancel: true,\n    })"
                    },
                    "startColumn": 23,
                    "startLine": 122
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterConfiguration.tsx"
                  },
                  "region": {
                    "endColumn": 7,
                    "endLine": 131,
                    "snippet": {
                      "text": "Swal.fire({\n      title: `Delete ${singular[entity]}?`,\n      html: `\u003cdiv style=\"text-align:left\"\u003e\u003cb\u003e${name}\u003c/b\u003e will be permanently removed.\u003cbr/\u003e\u003cbr/\u003eThis action cannot be undone.\u003c/div\u003e`,\n      icon: 'warning',\n      showCancelButton: true,\n      confirmButtonText: 'Yes, delete',\n      cancelButtonText: 'Cancel',\n      confirmButtonColor: 'hsl(0 84% 60%)',\n      focusCancel: true,\n    })"
                    },
                    "startColumn": 23,
                    "startLine": 122
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "SweetAlert renders the master-data removal confirmation using the saved name as HTML.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/MasterConfiguration.tsx"
                  },
                  "region": {
                    "endColumn": 7,
                    "endLine": 131,
                    "snippet": {
                      "text": "Swal.fire({\n      title: `Delete ${singular[entity]}?`,\n      html: `\u003cdiv style=\"text-align:left\"\u003e\u003cb\u003e${name}\u003c/b\u003e will be permanently removed.\u003cbr/\u003e\u003cbr/\u003eThis action cannot be undone.\u003c/div\u003e`,\n      icon: 'warning',\n      showCancelButton: true,\n      confirmButtonText: 'Yes, delete',\n      cancelButtonText: 'Cancel',\n      confirmButtonColor: 'hsl(0 84% 60%)',\n      focusCancel: true,\n    })"
                    },
                    "startColumn": 23,
                    "startLine": 122
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Submitted text can run as a script in other users' browsers",
          "control_id": "LOV.IN.BROWSER_OUTPUT_ESCAPING.V1",
          "control_ids": [
            "LOV.IN.BROWSER_OUTPUT_ESCAPING.V1"
          ],
          "control_threat": "An attacker's script runs in another user's session and acts as that user.\n",
          "control_title": "Caller input is escaped before it reaches a browser",
          "finding_family_key": "src/pages/admin/MasterConfiguration.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "handleDelete",
                  "kind": "function",
                  "name": "handleDelete"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/pages/admin/MasterConfiguration.tsx"
                },
                "region": {
                  "endColumn": 7,
                  "endLine": 131,
                  "snippet": {
                    "text": "Swal.fire({\n      title: `Delete ${singular[entity]}?`,\n      html: `\u003cdiv style=\"text-align:left\"\u003e\u003cb\u003e${name}\u003c/b\u003e will be permanently removed.\u003cbr/\u003e\u003cbr/\u003eThis action cannot be undone.\u003c/div\u003e`,\n      icon: 'warning',\n      showCancelButton: true,\n      confirmButtonText: 'Yes, delete',\n      cancelButtonText: 'Cancel',\n      confirmButtonColor: 'hsl(0 84% 60%)',\n      focusCancel: true,\n    })"
                  },
                  "startColumn": 23,
                  "startLine": 122
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "5010122c993fe16af6f06b35eb303590b9332bc65169d40e8847c3eb2032670e",
            "lovable/astImpact/v1": "8ebe4315bfd20b4c9a35757ddb80894156bf6d9bbff6bb4b44a25bd27b48f470",
            "lovable/astImpactContext/v1": "5010122c993fe16af6f06b35eb303590b9332bc65169d40e8847c3eb2032670e",
            "lovable/astImpactSymbol/v1": "04d791611d80b1a5572b661070dfeffd1cf2ec5fb4ad8e6adf2ea5b4ed21f6d6",
            "lovable/astLocation/v1": "8b58346cc669171d3923fa6824eed3a9cd51773f0f1da8ac7fea0f1249959ff3",
            "lovable/astOperation/v1": "d32c6c25a57be1142b24532a52e84a07ea8464a58a095c85c735cfa3926443dd",
            "lovable/astSymbol/v1": "04d791611d80b1a5572b661070dfeffd1cf2ec5fb4ad8e6adf2ea5b4ed21f6d6",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "497110ab81ef9a8ae707f464c14f93ca490136e9737a307cf6ad89387191ca62",
            "lovable/logicalLocation/v1": "0acce598cdc9a08878ea56612d2d022c30aa271b780186c780c57b15d878e12b",
            "lovable/primaryLocation/v1": "d15948889bd1170e89e96148496a3b45d7ba9004e19bb28b6bf4ad297578f84f",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "packet"
          },
          "projected_from_verdict": true,
          "subject": "MasterConfiguration deletion confirmation",
          "subject_kind": "object"
        }
      },
      {
        "id": "CLIENT_SIDE_AUTH",
        "internal_id": "lov_finding_b0ae7461f9cf7640",
        "category": "access_control",
        "name": "Any signed-in user can fake completed exports",
        "description": "Any signed-in user can make a nonexistent data export appear complete, so compliance reviews may rely on false export evidence.",
        "details": "Entry: Any authenticated user can call request_export_job and choose a non-null _row_count; the routine treats that unverified caller value as proof of completion.\nOperation: INSERT INTO public.audit_export_jobs with status set to completed whenever the caller supplies a non-null _row_count\nImpact: request_export_job is granted to authenticated, checks only authentication, a non-empty source and justification length, then durably inserts an audit_export_jobs row whose status ('completed'), completed_at, row_count, file_path and file_hash all come from the caller, creating a false completed-export governance record shown to staff on the export page.\n\nLocation: public.audit_export_jobs",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "Any authenticated user can call request_export_job and choose a non-null _row_count; the routine treats that unverified caller value as proof of completion.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260807143504_e0e38f7f-5b9f-466f-bb2a-d1301289eac0.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 145
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260807143504_e0e38f7f-5b9f-466f-bb2a-d1301289eac0.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 187
                  }
                }
              }
            ],
            "impact": "request_export_job is granted to authenticated, checks only authentication, a non-empty source and justification length, then durably inserts an audit_export_jobs row whose status ('completed'), completed_at, row_count, file_path and file_hash all come from the caller, creating a false completed-export governance record shown to staff on the export page.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260807143504_e0e38f7f-5b9f-466f-bb2a-d1301289eac0.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 169
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/admin/AuditExport.tsx"
                  },
                  "region": {
                    "endColumn": 129,
                    "endLine": 203,
                    "snippet": {
                      "text": "j.status === 'completed' ? 'default' : j.status === 'failed' ? 'destructive' : 'secondary'"
                    },
                    "startColumn": 39,
                    "startLine": 203
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "INSERT INTO public.audit_export_jobs with status set to completed whenever the caller supplies a non-null _row_count",
            "operation_kind": "construct",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260807143504_e0e38f7f-5b9f-466f-bb2a-d1301289eac0.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 169
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Users can award themselves a role, money, or a win",
          "control_id": "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1",
          "control_ids": [
            "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1"
          ],
          "control_threat": "The caller supplies the answer and the server records it, so a user awards themselves privilege, money, or a win.\n",
          "control_title": "Decisions that grant value or privilege derive from server state",
          "finding_family_key": "supabase/migrations/20260807143504_e0e38f7f-5b9f-466f-bb2a-d1301289eac0.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260807143504_e0e38f7f-5b9f-466f-bb2a-d1301289eac0.sql"
                },
                "region": {
                  "startColumn": 3,
                  "startLine": 169
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "ac06f28b5f91c693b5385b484bc236edefcc061dc99b68421068cd7801447083",
            "lovable/astImpactContext/v1": "240cb8c5ccb952bd4270cd080ef91cf9c6fdcf061d9a688bd52fbb9b04001949",
            "lovable/astImpactSymbol/v1": "5a614b04e457aa86a496bba0aee4de293d5fe2324653156d6613f0d2e6eebcd4",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/primaryLocation/v1": "2b55fb0c79bfbd1072c37d89b793cb427e53d8085240fdb9d1adf3df923a3889",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "public.audit_export_jobs",
          "subject_kind": "object"
        }
      },
      {
        "id": "CLIENT_SIDE_AUTH",
        "internal_id": "lov_finding_bce6364c089e96a6",
        "category": "access_control",
        "name": "Any settings editor can mark screening providers verified",
        "description": "Any settings editor can mark an unverified screening provider as trusted, so a false clean result can be treated as conclusive.",
        "details": "Entry: An authenticated user with settings edit permission can directly update integration_connections, including provider_verified; the write policy has no independent verification requirement for that field.\nOperation: Set provider_verified to true on a screening provider connection.\nImpact: invokeIntegration still derives executionMode 'real' from the caller-writable connection.provider_verified flag, and mapProviderResult then omits the SANDBOX state so a zero-hit mock response is recorded as SUCCESS_NO_MATCH, a conclusive provider state consumed as a clean screening outcome.\n\nLocation: public.integration_connections",
        "level": "error",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T12:07:29.410706032Z",
        "metadata": {
          "attack_path": {
            "entry": "An authenticated user with settings edit permission can directly update integration_connections, including provider_verified; the write policy has no independent verification requirement for that field.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260804065012_08abb314-e1b4-4aa5-a533-1e5230fd16c5.sql"
                  },
                  "region": {
                    "endLine": 94,
                    "startColumn": 1,
                    "startLine": 89
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260804065012_08abb314-e1b4-4aa5-a533-1e5230fd16c5.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 73
                  }
                }
              }
            ],
            "impact": "invokeIntegration still derives executionMode 'real' from the caller-writable connection.provider_verified flag, and mapProviderResult then omits the SANDBOX state so a zero-hit mock response is recorded as SUCCESS_NO_MATCH, a conclusive provider state consumed as a clean screening outcome.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/_shared/integration/invoke.ts"
                  },
                  "region": {
                    "endColumn": 80,
                    "endLine": 331,
                    "snippet": {
                      "text": "const mode: ExecutionMode = connection.provider_verified ? 'real' : 'mock';"
                    },
                    "startColumn": 5,
                    "startLine": 331
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/_shared/fp/screeningProvider.ts"
                  },
                  "region": {
                    "endColumn": 105,
                    "endLine": 241,
                    "snippet": {
                      "text": "const sandbox = Boolean(data?.sandbox) || result.executionMode === 'mock' || !result.providerVerified;"
                    },
                    "startColumn": 3,
                    "startLine": 241
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Set provider_verified to true on a screening provider connection.",
            "operation_kind": "update",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260804065012_08abb314-e1b4-4aa5-a533-1e5230fd16c5.sql"
                  },
                  "region": {
                    "endLine": 80,
                    "startColumn": 1,
                    "startLine": 79
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Users can award themselves a role, money, or a win",
          "control_id": "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1",
          "control_ids": [
            "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1"
          ],
          "control_threat": "The caller supplies the answer and the server records it, so a user awards themselves privilege, money, or a win.\n",
          "control_title": "Decisions that grant value or privilege derive from server state",
          "finding_family_key": "supabase/migrations/20260804065012_08abb314-e1b4-4aa5-a533-1e5230fd16c5.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260804065012_08abb314-e1b4-4aa5-a533-1e5230fd16c5.sql"
                },
                "region": {
                  "endLine": 80,
                  "startColumn": 1,
                  "startLine": 79
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_bce6364c089e96a6",
            "lovable/previousScanIdentity/v1": "lov_finding_bce6364c089e96a6",
            "lovable/primaryLocation/v1": "8e11c98391d47f2e242e41fa4feb703d740fd73ebbf6f31d17c7400856c62510",
            "lovable/unconfirmedRescans/v1": "1",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "a4966242-3f36-4883-9805-e63b77eb2b36"
          },
          "projected_from_verdict": true,
          "subject": "public.integration_connections",
          "subject_kind": "object"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_bfa2cfbeb0e5fa43",
        "category": "abusable_endpoints",
        "name": "Any signed-in user can expire every overdue license",
        "description": "Any signed-in user can expire every overdue license, so active license records can be changed outside the daily job.",
        "details": "Entry: The scheduled database function is granted to every signed-in user, and the function performs the global expiry sweep without checking the invoking identity or a scheduler credential.\nOperation: Updates every active license whose validity date has passed.\nImpact: The function performs a global UPDATE of public.licenses setting status='expired' and updated_at for every overdue row, a durable write outside the scheduled run.\n\nLocation: mark_expired_licenses",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T10:11:16.135444582Z",
        "metadata": {
          "attack_path": {
            "entry": "The scheduled database function is granted to every signed-in user, and the function performs the global expiry sweep without checking the invoking identity or a scheduler credential.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/baseline/92_grants_functions.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 731
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260619105848_87d220ee-7775-4952-b8e5-ced8ce987f47.sql"
                  },
                  "region": {
                    "startColumn": 1,
                    "startLine": 2
                  }
                }
              }
            ],
            "impact": "The function performs a global UPDATE of public.licenses setting status='expired' and updated_at for every overdue row, a durable write outside the scheduled run.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260619105848_87d220ee-7775-4952-b8e5-ced8ce987f47.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 12
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Updates every active license whose validity date has passed.",
            "operation_kind": "update",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260619105848_87d220ee-7775-4952-b8e5-ced8ce987f47.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 12
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Internal and scheduled jobs can be triggered from outside",
          "control_id": "LOV.EP.INTERNAL_ENDPOINT_SHARED_SECRET.V1",
          "control_ids": [
            "LOV.EP.INTERNAL_ENDPOINT_SHARED_SECRET.V1"
          ],
          "control_threat": "Anyone on the internet triggers an internal job.\n",
          "control_title": "Scheduled and internal endpoints authenticate their invoker",
          "finding_family_key": "supabase/baseline/92_grants_functions.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260619105848_87d220ee-7775-4952-b8e5-ced8ce987f47.sql"
                },
                "region": {
                  "startColumn": 3,
                  "startLine": 12
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_bfa2cfbeb0e5fa43",
            "lovable/previousScanIdentity/v1": "lov_finding_bfa2cfbeb0e5fa43",
            "lovable/primaryLocation/v1": "b944855c0dfc193a1f82c1f9fb38b06e25a4024cd770dbc747a1458cbaa608c0",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "4e59b1c8-9337-4de4-aa2b-fe1427921789"
          },
          "projected_from_verdict": true,
          "subject": "mark_expired_licenses",
          "subject_kind": "function"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_d146114b91ad99ab",
        "category": "abusable_endpoints",
        "name": "Anyone can send verification emails to other people",
        "description": "Anyone can send verification emails to any address in your app's name, so recipients can receive unsolicited messages.",
        "details": "Entry: A visitor chooses an address and an arbitrary verification purpose in the public request; only the sign-in-code purpose replaces the address with the signed-in user's own.\nOperation: Send an email verification code to the request-selected recipient.\nImpact: sendEmailWithFallback performs a real Resend API POST or SMTP send to the request-selected address, returning delivery success; the message leaves the system to a mailbox the caller picked.\n\nLocation: send-registration-otp",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T10:41:48.368863101Z",
        "metadata": {
          "attack_path": {
            "entry": "A visitor chooses an address and an arbitrary verification purpose in the public request; only the sign-in-code purpose replaces the address with the signed-in user's own.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 41
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 42
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 43
                  }
                }
              }
            ],
            "impact": "sendEmailWithFallback performs a real Resend API POST or SMTP send to the request-selected address, returning delivery success; the message leaves the system to a mailbox the caller picked.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 11,
                    "endLine": 178,
                    "snippet": {
                      "text": "sendEmailWithFallback(emailConfig, {\n          to: email,\n          subject,\n          text,\n          html,\n          origin: otpOrigin,\n        })"
                    },
                    "startColumn": 34,
                    "startLine": 172
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Send an email verification code to the request-selected recipient.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/send-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 11,
                    "endLine": 178,
                    "snippet": {
                      "text": "sendEmailWithFallback(emailConfig, {\n          to: email,\n          subject,\n          text,\n          html,\n          origin: otpOrigin,\n        })"
                    },
                    "startColumn": 34,
                    "startLine": 172
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Others can send messages or use service credits through your app",
          "control_id": "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1",
          "control_ids": [
            "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1"
          ],
          "control_threat": "A caller can send messages in the owner's name, use credits or incur usage charges on the owner's connected service accounts, or make the app send requests to destinations the caller chooses.\n",
          "control_title": "Outbound effects stay within what the requester may do",
          "finding_family_key": "supabase/functions/send-registration-otp/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/send-registration-otp/index.ts"
                },
                "region": {
                  "endColumn": 11,
                  "endLine": 178,
                  "snippet": {
                    "text": "sendEmailWithFallback(emailConfig, {\n          to: email,\n          subject,\n          text,\n          html,\n          origin: otpOrigin,\n        })"
                  },
                  "startColumn": 34,
                  "startLine": 172
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "49f9a501022c79648e550da6641ed2bc9ee909ad523ac63ce634c4240c043380",
            "lovable/astOperation/v1": "846418d036d70e16173ff3f22ed3b247334ccdc00346f0955646b51a43f0436b",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "f1b1ca24b8795b7a238472851cb8b0ea5501118fafbb0be8ef53523c87466613",
            "lovable/previousFindingRecheck/v1": "lov_finding_d146114b91ad99ab",
            "lovable/previousScanIdentity/v1": "lov_finding_d146114b91ad99ab",
            "lovable/primaryLocation/v1": "f4e0d0fafa2a3a350df268212696047e22b10d61a2528cfda0c908acad65e328",
            "lovable/unconfirmedRescans/v1": "1",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "a4966242-3f36-4883-9805-e63b77eb2b36"
          },
          "projected_from_verdict": true,
          "subject": "send-registration-otp",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_dc3f89ba7c10712a",
        "category": "access_control",
        "name": "Read-only application access can change delivery state",
        "description": "The same read-only application ACL authorizes reconciliation that updates an existing acknowledgement using service-role credentials.",
        "details": "Entry: The handler accepts caller-selected application_id after only can_read_application succeeds; that predicate admits external can_view access, and no write capability is checked before reconciliation.\nOperation: admin.rpc(\"set_acknowledgement_delivery_state\", ...) updates the existing acknowledgement's status, delivery metadata, retry count, and history.\nImpact: The service-role RPC at index.ts:318 executes the UPDATE in migration 20260807125000 at line 195, persisting status, provider, retry_count, delivered_at and delivery_history on the existing acknowledgement row.\n\nLocation: supabase/functions/application-acknowledgement/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:50:25.94455264Z",
        "metadata": {
          "attack_path": {
            "entry": "The handler accepts caller-selected application_id after only can_read_application succeeds; that predicate admits external can_view access, and no write capability is checked before reconciliation.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/application-acknowledgement/index.ts"
                  },
                  "region": {
                    "startColumn": 34,
                    "startLine": 181
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260721131422_e66777b5-9205-47bd-9d37-fb01b3f277b5.sql"
                  },
                  "region": {
                    "startColumn": 12,
                    "startLine": 28
                  }
                }
              }
            ],
            "impact": "The service-role RPC at index.ts:318 executes the UPDATE in migration 20260807125000 at line 195, persisting status, provider, retry_count, delivered_at and delivery_history on the existing acknowledgement row.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/application-acknowledgement/index.ts"
                  },
                  "region": {
                    "endColumn": 20,
                    "endLine": 324,
                    "snippet": {
                      "text": "admin.rpc(\"set_acknowledgement_delivery_state\", {\n          _acknowledgement_id: ack.id,\n          _status: mapped.status,\n          _provider: mapped.provider,\n          _provider_message_id: mapped.providerMessageId,\n          _failure_reason: mapped.failureReason,\n        } as never)"
                    },
                    "startColumn": 42,
                    "startLine": 318
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260807125000_6775b212-49e2-45bb-ae6d-b65283cc3afe.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 195
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "admin.rpc(\"set_acknowledgement_delivery_state\", ...) updates the existing acknowledgement's status, delivery metadata, retry count, and history.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/application-acknowledgement/index.ts"
                  },
                  "region": {
                    "endColumn": 20,
                    "endLine": 324,
                    "snippet": {
                      "text": "admin.rpc(\"set_acknowledgement_delivery_state\", {\n          _acknowledgement_id: ack.id,\n          _status: mapped.status,\n          _provider: mapped.provider,\n          _provider_message_id: mapped.providerMessageId,\n          _failure_reason: mapped.failureReason,\n        } as never)"
                    },
                    "startColumn": 42,
                    "startLine": 318
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/functions/application-acknowledgement/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/application-acknowledgement/index.ts"
                },
                "region": {
                  "endColumn": 20,
                  "endLine": 324,
                  "snippet": {
                    "text": "admin.rpc(\"set_acknowledgement_delivery_state\", {\n          _acknowledgement_id: ack.id,\n          _status: mapped.status,\n          _provider: mapped.provider,\n          _provider_message_id: mapped.providerMessageId,\n          _failure_reason: mapped.failureReason,\n        } as never)"
                  },
                  "startColumn": 42,
                  "startLine": 318
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astOperation/v1": "5030d240bde90bdfbd3e2e53e0e06f23a8e1db8d148d1cbd8c8ee5291104304b",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "deee6cde662f208b83ca8429cd7f992624a933a1082bc657cbf4fab3c0690aa8",
            "lovable/previousFindingRecheck/v1": "lov_finding_dc3f89ba7c10712a",
            "lovable/previousScanIdentity/v1": "lov_finding_dc3f89ba7c10712a",
            "lovable/primaryLocation/v1": "68592c759d56812b6e057f04c052a50f9399d3176bb28e9226ec685246ce91f1",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "e6787065-f325-4149-b7c3-05352d6d03c8"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/application-acknowledgement/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "CLIENT_SIDE_AUTH",
        "internal_id": "lov_finding_dece51d4146abb78_1f9f3e2c",
        "category": "access_control",
        "name": "Signed-in viewers can mark complaints as duplicates",
        "description": "Any signed-in user with complaint-view access can mark a complaint as a duplicate, so valid cases can be removed from review.",
        "details": "Entry: A signed-in user can call confirm_complaint_duplicate with chosen pair and parent IDs. Its guard calls public.has_complaint_perm with view_all, and public.has_complaint_perm maps view_all to ordinary complaint view access.\nOperation: Set a complaint's parent and mark its status as duplicate after a view-only permission check.\nImpact: The definer function's UPDATE durably sets public.complaints.status='duplicate' and parent_complaint_id (plus pair status='confirmed', decided_by) from caller-supplied pair/parent ids, bypassing RLS as postgres; this removes a complaint from review and is an authoritative record change, not a response-only effect.\n\nLocation: public.complaint_duplicate_pairs",
        "level": "error",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T12:07:29.410706032Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in user can call confirm_complaint_duplicate with chosen pair and parent IDs. Its guard calls public.has_complaint_perm with view_all, and public.has_complaint_perm maps view_all to ordinary complaint view access.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260721143345_027416b2-c58e-4c64-9910-5338e23b97c9.sql"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 11
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260828163916_ed6cc839-64cc-4506-82e5-6f74ca28d7a2.sql"
                  },
                  "region": {
                    "endColumn": 53,
                    "endLine": 306,
                    "startColumn": 6,
                    "startLine": 305
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260826100601_7ee547c0-afda-4ab5-b011-580131b6bd17.sql"
                  },
                  "region": {
                    "endLine": 42,
                    "startColumn": 1,
                    "startLine": 20
                  }
                }
              }
            ],
            "impact": "The definer function's UPDATE durably sets public.complaints.status='duplicate' and parent_complaint_id (plus pair status='confirmed', decided_by) from caller-supplied pair/parent ids, bypassing RLS as postgres; this removes a complaint from review and is an authoritative record change, not a response-only effect.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260828163916_ed6cc839-64cc-4506-82e5-6f74ca28d7a2.sql"
                  },
                  "region": {
                    "endColumn": 120,
                    "endLine": 331,
                    "startColumn": 3,
                    "startLine": 327
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Set a complaint's parent and mark its status as duplicate after a view-only permission check.",
            "operation_kind": "update",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260828163916_ed6cc839-64cc-4506-82e5-6f74ca28d7a2.sql"
                  },
                  "region": {
                    "endColumn": 120,
                    "endLine": 331,
                    "startColumn": 3,
                    "startLine": 327
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Users can award themselves a role, money, or a win",
          "control_id": "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1",
          "control_ids": [
            "LOV.AC.SERVER_DERIVED_PRIVILEGE_DECISIONS.V1"
          ],
          "control_threat": "The caller supplies the answer and the server records it, so a user awards themselves privilege, money, or a win.\n",
          "control_title": "Decisions that grant value or privilege derive from server state",
          "finding_family_key": "supabase/migrations/20260721143345_027416b2-c58e-4c64-9910-5338e23b97c9.sql",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260828163916_ed6cc839-64cc-4506-82e5-6f74ca28d7a2.sql"
                },
                "region": {
                  "endColumn": 120,
                  "endLine": 331,
                  "startColumn": 3,
                  "startLine": 327
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/primaryLocation/v1": "67571d8a9f4845ce427f9ad668ee4e1313761860f20ff688348fa98394119661",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "public.complaint_duplicate_pairs",
          "subject_kind": "object"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_e176228e0475e93b",
        "category": "abusable_endpoints",
        "name": "Anyone with a complaint reference and email can read it",
        "description": "Anyone who knows a complaint reference and the complainant's email can read its details, investigation findings and outcome, so private complaint information is exposed.",
        "details": "Entry: Anyone can submit a tracking request with a complaint reference and an email address; the handler passes both request-controlled values to the tracking function, which accepts an email match alone as authorization.\nOperation: admin.rpc(\"get_public_complaint_tracking_v2\", ...)\nImpact: The access-code credential check at migration line 826 is bypassed by the email-equality branch at 836-839; the handler then returns get_public_complaint_tracking_raw (846), whose projection includes the complaint description, investigation findings, outcome and closure reason.\n\nLocation: supabase/functions/public-complaint-intake/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T10:41:48.368863101Z",
        "metadata": {
          "attack_path": {
            "entry": "Anyone can submit a tracking request with a complaint reference and an email address; the handler passes both request-controlled values to the tracking function, which accepts an email match alone as authorization.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/public-complaint-intake/index.ts"
                  },
                  "region": {
                    "startColumn": 24,
                    "startLine": 235
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/public-complaint-intake/index.ts"
                  },
                  "region": {
                    "startColumn": 21,
                    "startLine": 244
                  }
                }
              }
            ],
            "impact": "The access-code credential check at migration line 826 is bypassed by the email-equality branch at 836-839; the handler then returns get_public_complaint_tracking_raw (846), whose projection includes the complaint description, investigation findings, outcome and closure reason.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/public-complaint-intake/index.ts"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 265,
                    "snippet": {
                      "text": "admin.rpc(\"get_public_complaint_tracking_v2\", {\n        p_reference: reference,\n        p_access_code: accessCode || null,\n        p_email: email || null,\n      })"
                    },
                    "startColumn": 37,
                    "startLine": 261
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260826051016_1eac35f8-f88b-41fa-85fe-1a2a978e46d2.sql"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 839,
                    "startColumn": 3,
                    "startLine": 836
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260826051016_1eac35f8-f88b-41fa-85fe-1a2a978e46d2.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 846
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "admin.rpc(\"get_public_complaint_tracking_v2\", ...)",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/public-complaint-intake/index.ts"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 265,
                    "snippet": {
                      "text": "admin.rpc(\"get_public_complaint_tracking_v2\", {\n        p_reference: reference,\n        p_access_code: accessCode || null,\n        p_email: email || null,\n      })"
                    },
                    "startColumn": 37,
                    "startLine": 261
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Private data can be read without checking who is asking",
          "control_id": "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1",
          "control_ids": [
            "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1"
          ],
          "control_threat": "An anonymous caller reads or changes another user's data through a handler.\n",
          "control_title": "Server handlers touching private data verify the caller",
          "finding_family_key": "supabase/functions/public-complaint-intake/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/public-complaint-intake/index.ts"
                },
                "region": {
                  "endColumn": 9,
                  "endLine": 265,
                  "snippet": {
                    "text": "admin.rpc(\"get_public_complaint_tracking_v2\", {\n        p_reference: reference,\n        p_access_code: accessCode || null,\n        p_email: email || null,\n      })"
                  },
                  "startColumn": 37,
                  "startLine": 261
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astOperation/v1": "223589bc5c04fba81969f121ed8a3a2eba1ee42975c09876b90ebb52a3b3111d",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "bea77b97342dfc85212d32e18b76cb7e2ffb0aabd700e1bb39588e62a6fa92fb",
            "lovable/previousFindingRecheck/v1": "lov_finding_e176228e0475e93b",
            "lovable/previousScanIdentity/v1": "lov_finding_e176228e0475e93b",
            "lovable/primaryLocation/v1": "92b02feffb1ce0a239346b7ff2018268d58fb21e5f1a68150675337dcf3f9c0f",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/public-complaint-intake/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "CLIENT_SIDE_AUTH",
        "internal_id": "lov_finding_e36321d3a31cf381",
        "category": "account_security",
        "name": "Anyone can view other complainants’ case histories",
        "description": "Anyone can sign up using a complainant’s email and view their case history, exposing sensitive complaint progress.",
        "details": "Entry: The public signup accepts an email supplied by the registrant; with the configured automatic email confirmation, a registrant can claim a complainant’s address.\nOperation: public.get_public_complaint_tracking accepts a signed-in user when the email in their account matches the complaint’s stored contact email, without checking email confirmation or mailbox proof.\nImpact: The wrapper admits any caller whose auth.users email equals the complaint's stored contact email, then calls the raw function which reads public.complaints (status, details, timeline, investigation findings/outcome) and returns them.",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:03:14.434020681Z",
        "metadata": {
          "attack_path": {
            "entry": "The public signup accepts an email supplied by the registrant; with the configured automatic email confirmation, a registrant can claim a complainant’s address.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/contexts/AuthContext.tsx"
                  },
                  "region": {
                    "startLine": 254
                  }
                }
              }
            ],
            "impact": "The wrapper admits any caller whose auth.users email equals the complaint's stored contact email, then calls the raw function which reads public.complaints (status, details, timeline, investigation findings/outcome) and returns them.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260727134054_c7e7a9fb-df75-430e-bf0b-301c9753f24f.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 75
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260727134054_c7e7a9fb-df75-430e-bf0b-301c9753f24f.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 85
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "public.get_public_complaint_tracking accepts a signed-in user when the email in their account matches the complaint’s stored contact email, without checking email confirmation or mailbox proof.",
            "operation_kind": "assignment",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260727134054_c7e7a9fb-df75-430e-bf0b-301c9753f24f.sql"
                  },
                  "region": {
                    "startColumn": 3,
                    "startLine": 75
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Privileged roles can be claimed with an unverified email",
          "control_id": "LOV.AUTH.VERIFIED_EMAIL_PRIVILEGE.V1",
          "control_ids": [
            "LOV.AUTH.VERIFIED_EMAIL_PRIVILEGE.V1"
          ],
          "control_threat": "An attacker signs up with someone else's unverified address and receives their role or data.\n",
          "control_title": "Privileges from an email attribute require a verified email",
          "finding_family_key": "src/contexts/AuthContext.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/migrations/20260727134054_c7e7a9fb-df75-430e-bf0b-301c9753f24f.sql"
                },
                "region": {
                  "startColumn": 3,
                  "startLine": 75
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/authoredAccessMode/v2": "public",
            "lovable/previousFindingRecheck/v1": "lov_finding_e36321d3a31cf381",
            "lovable/previousScanIdentity/v1": "lov_finding_e36321d3a31cf381",
            "lovable/primaryLocation/v1": "b122bdaef829f6428e85a75d4cf6901835c0292a7f97161f04e8dde88e1d700e",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "",
          "subject_kind": "project"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_e36ddfe01ce9b199",
        "category": "abusable_endpoints",
        "name": "Anyone can check which emails passed verification",
        "description": "Anyone can check whether an email passed registration verification, so applicants can be identified and targeted.",
        "details": "Entry: An internet visitor supplies an email and sets the check-only option in the verification request; this branch does not require the registration code.\nOperation: Query stored verification records for the request-supplied email and return whether any verified record exists.\nImpact: checkOnly returns { verified } for any caller-supplied email, reading a durable otp_verifications row whose verified_at is set only by the code comparison the caller never supplies. Authentication is absent: line 51 requires only an email when checkOnly is true, and the token-binding branch runs only for purpose login_2fa.\n\nLocation: supabase/functions/verify-registration-otp/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "An internet visitor supplies an email and sets the check-only option in the verification request; this branch does not require the registration code.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/verify-registration-otp/index.ts"
                  },
                  "region": {
                    "startColumn": 124,
                    "startLine": 30
                  }
                }
              }
            ],
            "impact": "checkOnly returns { verified } for any caller-supplied email, reading a durable otp_verifications row whose verified_at is set only by the code comparison the caller never supplies. Authentication is absent: line 51 requires only an email when checkOnly is true, and the token-binding branch runs only for purpose login_2fa.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/verify-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 18,
                    "endLine": 69,
                    "snippet": {
                      "text": "supabaseAdmin\n        .from(\"otp_verifications\")\n        .select(\"id\")\n        .eq(\"user_email\", normalizedEmail)\n        .eq(\"channel\", channel)\n        .eq(\"purpose\", purpose)\n        .not(\"verified_at\", \"is\", null)\n        .order(\"created_at\", { ascending: false })\n        .limit(1)"
                    },
                    "startColumn": 27,
                    "startLine": 61
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/verify-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 10,
                    "endLine": 86,
                    "snippet": {
                      "text": "return new Response(JSON.stringify({ verified: !!verifiedRecords?.length }), {\n        status: 200,\n        headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n      });"
                    },
                    "startColumn": 7,
                    "startLine": 83
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Query stored verification records for the request-supplied email and return whether any verified record exists.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/verify-registration-otp/index.ts"
                  },
                  "region": {
                    "endColumn": 18,
                    "endLine": 69,
                    "snippet": {
                      "text": "supabaseAdmin\n        .from(\"otp_verifications\")\n        .select(\"id\")\n        .eq(\"user_email\", normalizedEmail)\n        .eq(\"channel\", channel)\n        .eq(\"purpose\", purpose)\n        .not(\"verified_at\", \"is\", null)\n        .order(\"created_at\", { ascending: false })\n        .limit(1)"
                    },
                    "startColumn": 27,
                    "startLine": 61
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Private data can be read without checking who is asking",
          "control_id": "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
            "LOV.EP.PRIVATE_DATA_CALLER_AUTH.V1"
          ],
          "control_threat": "An anonymous caller reads or changes another user's data through a handler.\n",
          "control_title": "Server handlers touching private data verify the caller",
          "finding_family_key": "supabase/functions/verify-registration-otp/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/verify-registration-otp/index.ts"
                },
                "region": {
                  "endColumn": 18,
                  "endLine": 69,
                  "snippet": {
                    "text": "supabaseAdmin\n        .from(\"otp_verifications\")\n        .select(\"id\")\n        .eq(\"user_email\", normalizedEmail)\n        .eq(\"channel\", channel)\n        .eq(\"purpose\", purpose)\n        .not(\"verified_at\", \"is\", null)\n        .order(\"created_at\", { ascending: false })\n        .limit(1)"
                  },
                  "startColumn": 27,
                  "startLine": 61
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "42fd309427364554562c3107bd6f16505effe8d15279bf19c4c541acc6ae7a5d",
            "lovable/astOperation/v1": "c772d1eb25635951a12a74e194bf3b15f937a36bfd0f10e2568890c0c6dab06b",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "99938b85df75e60b824b1f945979de7efd758bf3a5e16f1ba1f2bb63efb375a4",
            "lovable/primaryLocation/v1": "784980a8bdef7a67a7f63c62a00850d97a033dd087921bd1f01a86ae63f62404",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/verify-registration-otp/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_e7bb9bfd709db8ae",
        "category": "abusable_endpoints",
        "name": "Workflow callers can write recipient notification emails",
        "description": "A permitted workflow actor controls subject and body overrides forwarded with configured action notifications.",
        "details": "Entry: A caller who passes the application_management.workflow_action gate supplies notification_overrides; the handler copies each request item's subject and body into the override map.\nOperation: For each enabled notification binding for the requested step and action, the handler invokes dispatch-notification-event.\nImpact: dispatch-notification-event applies vars.subject_override/body_override ahead of templates and invokes send-notification with type email, to the server-resolved recipient email, subject: emailSubject and body: emailBody.\n\nLocation: supabase/functions/perform-workflow-action/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T09:50:25.94455264Z",
        "metadata": {
          "attack_path": {
            "entry": "A caller who passes the application_management.workflow_action gate supplies notification_overrides; the handler copies each request item's subject and body into the override map.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/perform-workflow-action/index.ts"
                  },
                  "region": {
                    "startColumn": 11,
                    "startLine": 89
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/perform-workflow-action/index.ts"
                  },
                  "region": {
                    "startColumn": 9,
                    "startLine": 94
                  }
                }
              }
            ],
            "impact": "dispatch-notification-event applies vars.subject_override/body_override ahead of templates and invokes send-notification with type email, to the server-resolved recipient email, subject: emailSubject and body: emailBody.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/perform-workflow-action/index.ts"
                  },
                  "region": {
                    "endColumn": 15,
                    "endLine": 525,
                    "snippet": {
                      "text": "admin.functions.invoke(\"dispatch-notification-event\", {\n              body: {\n                event_key: (row as any).event_key,\n                entity_type: \"application\",\n                entity_id: application_id,\n                payload: {\n                  application_id,\n                  action_type: raw_action,\n                  comments,\n                  actor_id: caller.id,\n                  step_id,\n                  action_notification_override: true,\n                  template_id: (row as any).template_id,\n                  recipient_type: (row as any).recipient_type,\n                  recipient_config: (row as any).recipient_config,\n                  binding_id: (row as any).id,\n                  subject_override: override?.subject,\n                  body_override: override?.body,\n                },\n              },\n            })"
                    },
                    "startColumn": 19,
                    "startLine": 505
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "For each enabled notification binding for the requested step and action, the handler invokes dispatch-notification-event.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/perform-workflow-action/index.ts"
                  },
                  "region": {
                    "endColumn": 15,
                    "endLine": 525,
                    "snippet": {
                      "text": "admin.functions.invoke(\"dispatch-notification-event\", {\n              body: {\n                event_key: (row as any).event_key,\n                entity_type: \"application\",\n                entity_id: application_id,\n                payload: {\n                  application_id,\n                  action_type: raw_action,\n                  comments,\n                  actor_id: caller.id,\n                  step_id,\n                  action_notification_override: true,\n                  template_id: (row as any).template_id,\n                  recipient_type: (row as any).recipient_type,\n                  recipient_config: (row as any).recipient_config,\n                  binding_id: (row as any).id,\n                  subject_override: override?.subject,\n                  body_override: override?.body,\n                },\n              },\n            })"
                    },
                    "startColumn": 19,
                    "startLine": 505
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Others can send messages or use service credits through your app",
          "control_id": "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1",
          "control_ids": [
            "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1"
          ],
          "control_threat": "A caller can send messages in the owner's name, use credits or incur usage charges on the owner's connected service accounts, or make the app send requests to destinations the caller chooses.\n",
          "control_title": "Outbound effects stay within what the requester may do",
          "finding_family_key": "supabase/functions/perform-workflow-action/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "handler",
                  "kind": "function",
                  "name": "handler"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/perform-workflow-action/index.ts"
                },
                "region": {
                  "endColumn": 15,
                  "endLine": 525,
                  "snippet": {
                    "text": "admin.functions.invoke(\"dispatch-notification-event\", {\n              body: {\n                event_key: (row as any).event_key,\n                entity_type: \"application\",\n                entity_id: application_id,\n                payload: {\n                  application_id,\n                  action_type: raw_action,\n                  comments,\n                  actor_id: caller.id,\n                  step_id,\n                  action_notification_override: true,\n                  template_id: (row as any).template_id,\n                  recipient_type: (row as any).recipient_type,\n                  recipient_config: (row as any).recipient_config,\n                  binding_id: (row as any).id,\n                  subject_override: override?.subject,\n                  body_override: override?.body,\n                },\n              },\n            })"
                  },
                  "startColumn": 19,
                  "startLine": 505
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "2663af2eeb92d4d3f6de9e298706a8a4bddf6ea321803a3225aa80d2cc20bd33",
            "lovable/astImpact/v1": "aa704b4044b144a154f3e1b84c76b6a446b356fdeaa48007f1a6d7848db7d58a",
            "lovable/astImpactContext/v1": "2663af2eeb92d4d3f6de9e298706a8a4bddf6ea321803a3225aa80d2cc20bd33",
            "lovable/astImpactSymbol/v1": "1fcc3f8ce4ff5183f084eac005819036d72ae30db48eb077904ab06ac1609960",
            "lovable/astLocation/v1": "99747c501fe8aca4f6fd63db409e6587ca051ec013603b4b6954f6c915368f75",
            "lovable/astOperation/v1": "4e64d2bb6a3087758e39a669e7b6c8f5f1e825c8c4cd725a03d30c9fe3838c5e",
            "lovable/astSymbol/v1": "1fcc3f8ce4ff5183f084eac005819036d72ae30db48eb077904ab06ac1609960",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "aec8c6681e0dddfc8cd78c7fbdda242f1e248a62892a8caae135d3a42f7daba7",
            "lovable/logicalLocation/v1": "b103529e50b61e42fa989faf345ec506dfed305769a4db621c03ff3efc8033e1",
            "lovable/previousFindingRecheck/v1": "lov_finding_e7bb9bfd709db8ae",
            "lovable/previousScanIdentity/v1": "lov_finding_e7bb9bfd709db8ae",
            "lovable/primaryLocation/v1": "07e14e90e4ece93fdfebb1e97ebe20aabf9bf20e2f70fd4a57a8402dc29a2156",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/perform-workflow-action/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "OPEN_ENDPOINTS",
        "internal_id": "lov_finding_e8326a2961013149",
        "category": "abusable_endpoints",
        "name": "Settings editors can probe arbitrary public hosts",
        "description": "The endpoint fetches a connection URL that a caller with settings.edit can choose through the writable connection record; validation blocks private addresses but imposes no host allowlist.",
        "details": "Entry: The handler accepts a caller-selected connection_id and uses the stored base_url. Authenticated users with settings.edit may write integration_connections, including base_url, under the integration_connections_write policy.\nOperation: Fetch the stored connection base_url after checking only that it is public HTTPS, without restricting it to an approved host.\nImpact: fetch(conn.base_url) with redirect:'manual' runs only after checkDestination, which enforces https and blocks loopback/private/metadata hosts but is no host allowlist; the response body is discarded and only status/latency is returned, so the requester obtains a blind reachability probe of any public https host plus log writes.\n\nLocation: supabase/functions/integration-test-connection/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T07:57:11.685790929Z",
        "metadata": {
          "attack_path": {
            "entry": "The handler accepts a caller-selected connection_id and uses the stored base_url. Authenticated users with settings.edit may write integration_connections, including base_url, under the integration_connections_write policy.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/integration-test-connection/index.ts"
                  },
                  "region": {
                    "startColumn": 22,
                    "startLine": 17
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/integration-test-connection/index.ts"
                  },
                  "region": {
                    "startColumn": 27,
                    "startLine": 22
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/migrations/20260804065012_08abb314-e1b4-4aa5-a533-1e5230fd16c5.sql"
                  },
                  "region": {
                    "startColumn": 7,
                    "startLine": 90
                  }
                }
              }
            ],
            "impact": "fetch(conn.base_url) with redirect:'manual' runs only after checkDestination, which enforces https and blocks loopback/private/metadata hosts but is no host allowlist; the response body is discarded and only status/latency is returned, so the requester obtains a blind reachability probe of any public https host plus log writes.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/integration-test-connection/index.ts"
                  },
                  "region": {
                    "endColumn": 62,
                    "endLine": 52,
                    "snippet": {
                      "text": "conn.requires_credentials \u0026\u0026 !cred?.secret_ref"
                    },
                    "startColumn": 16,
                    "startLine": 52
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/integration-test-connection/index.ts"
                  },
                  "region": {
                    "endColumn": 8,
                    "endLine": 80,
                    "snippet": {
                      "text": "try {\n        const res = await fetch(conn.base_url, {\n          method: 'GET',\n          redirect: 'manual',\n          signal: controller.signal,\n          headers: { 'User-Agent': 'RegulatoryPlatform-IntegrationProbe/1.0' },\n        });\n        httpStatus = res.status;\n        await res.arrayBuffer().catch(() =\u003e undefined);\n        // Any HTTP response proves reachability; auth/route errors are still \"reachable\".\n        ok = res.status \u003c 500;\n        message = ok\n          ? `Endpoint reachable (HTTP ${res.status}).`\n          : `Endpoint returned HTTP ${res.status}.`;\n      } catch (e) {\n        message = e instanceof Error \u0026\u0026 e.name === 'AbortError'\n          ? `Endpoint did not respond within ${timeout} ms.`\n          : `Endpoint unreachable: ${e instanceof Error ? e.message : String(e)}`;\n      } finally {\n        clearTimeout(timer);\n      }"
                    },
                    "startColumn": 7,
                    "startLine": 60
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Fetch the stored connection base_url after checking only that it is public HTTPS, without restricting it to an approved host.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/integration-test-connection/index.ts"
                  },
                  "region": {
                    "endColumn": 3,
                    "endLine": 119,
                    "snippet": {
                      "text": "Deno.serve(async (req) =\u003e {\n  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }\n  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });\n\n  const gate = await requireUserPermission(req, 'settings', 'edit');\n  if (!gate.ok) return gate.response;\n  const { userId, adminClient } = gate;\n\n  try {\n    const body = await req.json().catch(() =\u003e ({}));\n    const connectionId = String(body.connection_id ?? '').trim();\n    if (!connectionId) return jsonResponse({ error: 'connection_id is required' }, 400);\n\n    const { data: conn, error: connErr } = await adminClient\n      .from('integration_connections')\n      .select('id, integration_key, name, base_url, protocol, timeout_ms, requires_credentials')\n      .eq('id', connectionId)\n      .maybeSingle();\n    if (connErr) return jsonResponse({ error: connErr.message }, 200);\n    if (!conn) return jsonResponse({ error: 'Connection not found' }, 404);\n\n    const { data: cred } = await adminClient\n      .from('integration_credentials')\n      .select('secret_ref, masked_hint')\n      .eq('connection_id', connectionId)\n      .eq('is_current', true)\n      .maybeSingle();\n\n    const timeout = Math.min(Math.max(conn.timeout_ms ?? 15000, 1000), 60000);\n    const started = Date.now();\n\n    let ok = false;\n    let httpStatus: number | null = null;\n    let message = '';\n\n    if (!conn.base_url) {\n      message = conn.protocol === 'SMTP'\n        ? 'No endpoint configured — SMTP delivery is verified through the notification channel health console.'\n        : 'No endpoint URL configured for this connection.';\n    } else if (conn.requires_credentials \u0026\u0026 !cred?.secret_ref) {\n      message = 'No credential configured — connection cannot be probed.';\n    } else if (!(await checkDestination(conn.base_url)).ok) {\n      // Only public https destinations are probed; internal and private addresses are refused.\n      message = 'Endpoint address is not allowed: use a public https address.';\n    } else {\n      const controller = new AbortController();\n      const timer = setTimeout(() =\u003e controller.abort(), timeout);\n      try {\n        const res = await fetch(conn.base_url, {\n          method: 'GET',\n          redirect: 'manual',\n          signal: controller.signal,\n          headers: { 'User-Agent': 'RegulatoryPlatform-IntegrationProbe/1.0' },\n        });\n        httpStatus = res.status;\n        await res.arrayBuffer().catch(() =\u003e undefined);\n        // Any HTTP response proves reachability; auth/route errors are still \"reachable\".\n        ok = res.status \u003c 500;\n        message = ok\n          ? `Endpoint reachable (HTTP ${res.status}).`\n          : `Endpoint returned HTTP ${res.status}.`;\n      } catch (e) {\n        message = e instanceof Error \u0026\u0026 e.name === 'AbortError'\n          ? `Endpoint did not respond within ${timeout} ms.`\n          : `Endpoint unreachable: ${e instanceof Error ? e.message : String(e)}`;\n      } finally {\n        clearTimeout(timer);\n      }\n    }\n\n    const latency = Date.now() - started;\n    const nowIso = new Date().toISOString();\n\n    await adminClient\n      .from('integration_connections')\n      .update({\n        last_test_at: nowIso,\n        last_test_latency_ms: latency,\n        status: ok ? 'active' : 'error',\n        ...(ok\n          ? { last_success_at: nowIso, last_error: null }\n          : { last_error_at: nowIso, last_error: message }),\n      })\n      .eq('id', connectionId);\n\n    await logIntegration(adminClient as never, {\n      direction: 'outbound',\n      integrationKey: conn.integration_key,\n      endpoint: conn.base_url,\n      method: 'GET',\n      status: ok ? 'success' : 'failure',\n      httpStatus,\n      actorId: userId,\n      entityType: 'integration_connection',\n      entityId: connectionId,\n      requestSummary: 'Manual test connection (no business data created)',\n      responseSummary: message,\n      error: ok ? null : message,\n      durationMs: latency,\n      metadata: { probe: true, connection_name: conn.name },\n    });\n\n    return jsonResponse({ ok, message, latency_ms: latency, http_status: httpStatus });\n  } catch (e) {\n    return jsonResponse({ error: e instanceof Error ? e.message : 'Unexpected error' }, 200);\n  }\n})"
                    },
                    "startColumn": 1,
                    "startLine": 13
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Others can send messages or use service credits through your app",
          "control_id": "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1",
          "control_ids": [
            "LOV.EP.OUTBOUND_ACTION_ABUSE_PROTECTION.V1"
          ],
          "control_threat": "A caller can send messages in the owner's name, use credits or incur usage charges on the owner's connected service accounts, or make the app send requests to destinations the caller chooses.\n",
          "control_title": "Outbound effects stay within what the requester may do",
          "finding_family_key": "supabase/functions/integration-test-connection/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/integration-test-connection/index.ts"
                },
                "region": {
                  "endColumn": 3,
                  "endLine": 119,
                  "snippet": {
                    "text": "Deno.serve(async (req) =\u003e {\n  { const __sfRefusal = await secondFactorRefusal(req); if (__sfRefusal) return __sfRefusal; }\n  if (req.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });\n\n  const gate = await requireUserPermission(req, 'settings', 'edit');\n  if (!gate.ok) return gate.response;\n  const { userId, adminClient } = gate;\n\n  try {\n    const body = await req.json().catch(() =\u003e ({}));\n    const connectionId = String(body.connection_id ?? '').trim();\n    if (!connectionId) return jsonResponse({ error: 'connection_id is required' }, 400);\n\n    const { data: conn, error: connErr } = await adminClient\n      .from('integration_connections')\n      .select('id, integration_key, name, base_url, protocol, timeout_ms, requires_credentials')\n      .eq('id', connectionId)\n      .maybeSingle();\n    if (connErr) return jsonResponse({ error: connErr.message }, 200);\n    if (!conn) return jsonResponse({ error: 'Connection not found' }, 404);\n\n    const { data: cred } = await adminClient\n      .from('integration_credentials')\n      .select('secret_ref, masked_hint')\n      .eq('connection_id', connectionId)\n      .eq('is_current', true)\n      .maybeSingle();\n\n    const timeout = Math.min(Math.max(conn.timeout_ms ?? 15000, 1000), 60000);\n    const started = Date.now();\n\n    let ok = false;\n    let httpStatus: number | null = null;\n    let message = '';\n\n    if (!conn.base_url) {\n      message = conn.protocol === 'SMTP'\n        ? 'No endpoint configured — SMTP delivery is verified through the notification channel health console.'\n        : 'No endpoint URL configured for this connection.';\n    } else if (conn.requires_credentials \u0026\u0026 !cred?.secret_ref) {\n      message = 'No credential configured — connection cannot be probed.';\n    } else if (!(await checkDestination(conn.base_url)).ok) {\n      // Only public https destinations are probed; internal and private addresses are refused.\n      message = 'Endpoint address is not allowed: use a public https address.';\n    } else {\n      const controller = new AbortController();\n      const timer = setTimeout(() =\u003e controller.abort(), timeout);\n      try {\n        const res = await fetch(conn.base_url, {\n          method: 'GET',\n          redirect: 'manual',\n          signal: controller.signal,\n          headers: { 'User-Agent': 'RegulatoryPlatform-IntegrationProbe/1.0' },\n        });\n        httpStatus = res.status;\n        await res.arrayBuffer().catch(() =\u003e undefined);\n        // Any HTTP response proves reachability; auth/route errors are still \"reachable\".\n        ok = res.status \u003c 500;\n        message = ok\n          ? `Endpoint reachable (HTTP ${res.status}).`\n          : `Endpoint returned HTTP ${res.status}.`;\n      } catch (e) {\n        message = e instanceof Error \u0026\u0026 e.name === 'AbortError'\n          ? `Endpoint did not respond within ${timeout} ms.`\n          : `Endpoint unreachable: ${e instanceof Error ? e.message : String(e)}`;\n      } finally {\n        clearTimeout(timer);\n      }\n    }\n\n    const latency = Date.now() - started;\n    const nowIso = new Date().toISOString();\n\n    await adminClient\n      .from('integration_connections')\n      .update({\n        last_test_at: nowIso,\n        last_test_latency_ms: latency,\n        status: ok ? 'active' : 'error',\n        ...(ok\n          ? { last_success_at: nowIso, last_error: null }\n          : { last_error_at: nowIso, last_error: message }),\n      })\n      .eq('id', connectionId);\n\n    await logIntegration(adminClient as never, {\n      direction: 'outbound',\n      integrationKey: conn.integration_key,\n      endpoint: conn.base_url,\n      method: 'GET',\n      status: ok ? 'success' : 'failure',\n      httpStatus,\n      actorId: userId,\n      entityType: 'integration_connection',\n      entityId: connectionId,\n      requestSummary: 'Manual test connection (no business data created)',\n      responseSummary: message,\n      error: ok ? null : message,\n      durationMs: latency,\n      metadata: { probe: true, connection_name: conn.name },\n    });\n\n    return jsonResponse({ ok, message, latency_ms: latency, http_status: httpStatus });\n  } catch (e) {\n    return jsonResponse({ error: e instanceof Error ? e.message : 'Unexpected error' }, 200);\n  }\n})"
                  },
                  "startColumn": 1,
                  "startLine": 13
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astOperation/v1": "ecca60b03d6563c634685eefd3bede56caf6e205e3ae490d2885570c0af83abb",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "d7ce0db7984d2b9711e577c3662b33f9ee16d778815eb9de8cc8181fcfe7c7c5",
            "lovable/previousScanIdentity/v1": "lov_finding_87de987b5600a41b",
            "lovable/primaryLocation/v1": "98465ff3a65c9cd3d4b0c9af59261ad6dc67d23234657bbac226a367c9a1b282",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/integration-test-connection/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_f05b7acd0250f223",
        "category": "access_control",
        "name": "View permission can trigger privileged breach writes",
        "description": "The endpoint authorizes only returns_management:view, then uses its service-role client to persist breach records without requiring mutation permission.",
        "details": "Entry: A signed-in caller with `returns_management:view` can POST an accessible `return_id`; `refuseUnlessReturnReadable` only checks read access.\nOperation: Call `record_return_breach` with the service-role client to create a breach for the named return.\nImpact: admin.rpc(\"record_return_breach\") inserts rows into public.return_threshold_breaches via the service-role client, and the inspected record_return_breach definition performs the insert with no permission or auth.uid() check, so the write is durable and outside the caller's view-only authority.\n\nLocation: supabase/functions/evaluate-return-prudential/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T07:57:11.685790929Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in caller with `returns_management:view` can POST an accessible `return_id`; `refuseUnlessReturnReadable` only checks read access.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/evaluate-return-prudential/index.ts"
                  },
                  "region": {
                    "startColumn": 25,
                    "startLine": 184
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/evaluate-return-prudential/index.ts"
                  },
                  "region": {
                    "startColumn": 28,
                    "startLine": 203
                  }
                }
              }
            ],
            "impact": "admin.rpc(\"record_return_breach\") inserts rows into public.return_threshold_breaches via the service-role client, and the inspected record_return_breach definition performs the insert with no permission or auth.uid() check, so the write is durable and outside the caller's view-only authority.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/evaluate-return-prudential/index.ts"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 377,
                    "snippet": {
                      "text": "admin.rpc(\"record_return_breach\", {\n        _return_id: return_id, _metric_key: b.metric_key, _level: b.level,\n        _value: b.value, _threshold_value: b.threshold_value, _comparator: b.comparator,\n        _risk_level: b.risk_level,\n      })"
                    },
                    "startColumn": 40,
                    "startLine": 373
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Call `record_return_breach` with the service-role client to create a breach for the named return.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/evaluate-return-prudential/index.ts"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 377,
                    "snippet": {
                      "text": "admin.rpc(\"record_return_breach\", {\n        _return_id: return_id, _metric_key: b.metric_key, _level: b.level,\n        _value: b.value, _threshold_value: b.threshold_value, _comparator: b.comparator,\n        _risk_level: b.risk_level,\n      })"
                    },
                    "startColumn": 40,
                    "startLine": 373
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/functions/evaluate-return-prudential/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/evaluate-return-prudential/index.ts"
                },
                "region": {
                  "endColumn": 9,
                  "endLine": 377,
                  "snippet": {
                    "text": "admin.rpc(\"record_return_breach\", {\n        _return_id: return_id, _metric_key: b.metric_key, _level: b.level,\n        _value: b.value, _threshold_value: b.threshold_value, _comparator: b.comparator,\n        _risk_level: b.risk_level,\n      })"
                  },
                  "startColumn": 40,
                  "startLine": 373
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "8d601bc01c7ab7cc8c4488cf82529891eaa182d75a02bb0ce3f67ab19fe1cada",
            "lovable/astOperation/v1": "0c20e96f31520c88299fcb0576036a605ffb429f370ce247153065134a2e3123",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "0e27435cf3f8f9ed9437c657fcfd960fd01635af5f91ca4ad8af27a5d7602d5d",
            "lovable/previousFindingRecheck/v1": "lov_finding_f05b7acd0250f223",
            "lovable/previousScanIdentity/v1": "lov_finding_f05b7acd0250f223",
            "lovable/primaryLocation/v1": "28cb89ecbaa1329144d4dfb96074070fd9f39896b0bab691578a773aae630e8b",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/evaluate-return-prudential/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "INPUT_VALIDATION",
        "internal_id": "lov_finding_f3881940e51d0166",
        "category": "unsafe_input",
        "name": "A workflow manager can run code through workflow removal",
        "description": "A workflow manager can run code in another manager’s browser through the workflow-removal prompt, so their signed-in session and records can be exposed or changed.",
        "details": "Entry: A workflow manager changes and saves an existing workflow name, then another manager opens the history-protected removal prompt for that workflow.\nOperation: SweetAlert renders the workflow-history removal confirmation with the saved name in its HTML.\nImpact: wf.name is durably stored via updateWorkflow (line 677) and interpolated unescaped into Swal.fire html at line 491, so a crafted workflow name executes script in another workflow manager's browser when they open the delete/retire prompt. Requires the same configuration privilege and a workflow with case history, hence warn.\n\nLocation: WorkflowList workflow-history removal prompt",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "A workflow manager changes and saves an existing workflow name, then another manager opens the history-protected removal prompt for that workflow.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/workflows/WorkflowList.tsx"
                  },
                  "region": {
                    "endColumn": 84,
                    "endLine": 1239,
                    "startColumn": 39,
                    "startLine": 1239
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/workflows/WorkflowList.tsx"
                  },
                  "region": {
                    "endColumn": 37,
                    "endLine": 677,
                    "startColumn": 9,
                    "startLine": 677
                  }
                }
              }
            ],
            "impact": "wf.name is durably stored via updateWorkflow (line 677) and interpolated unescaped into Swal.fire html at line 491, so a crafted workflow name executes script in another workflow manager's browser when they open the delete/retire prompt. Requires the same configuration privilege and a workflow with case history, hence warn.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/workflows/WorkflowList.tsx"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 500,
                    "snippet": {
                      "text": "Swal.fire({\n        title: 'Cannot delete — workflow has case history',\n        html: `\u003cp\u003e\"\u003cstrong\u003e${wf.name}\u003c/strong\u003e\" has \u003cstrong\u003e${depCount}\u003c/strong\u003e active or historical case${depCount === 1 ? '' : 's'} recorded against it.\u003c/p\u003e\u003cp style=\"margin-top:8px\"\u003eRetire it instead. Retirement stops it being used for new cases while preserving the definition, every version, all steps and the full case history.\u003c/p\u003e`,\n        icon: 'warning',\n        input: 'textarea',\n        inputLabel: 'Reason for retirement',\n        inputPlaceholder: 'Why is this workflow being retired?',\n        inputValidator: value =\u003e (value \u0026\u0026 value.trim().length \u003e= 10 ? undefined : 'Record a reason of at least 10 characters'),\n        showCancelButton: true,\n        confirmButtonText: 'Retire workflow',\n        cancelButtonText: 'Cancel',\n      })"
                    },
                    "startColumn": 25,
                    "startLine": 489
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/workflows/WorkflowList.tsx"
                  },
                  "region": {
                    "endColumn": 134,
                    "endLine": 491,
                    "snippet": {
                      "text": "depCount === 1 ? '' : 's'"
                    },
                    "startColumn": 109,
                    "startLine": 491
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "SweetAlert renders the workflow-history removal confirmation with the saved name in its HTML.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/pages/workflows/WorkflowList.tsx"
                  },
                  "region": {
                    "endColumn": 9,
                    "endLine": 500,
                    "snippet": {
                      "text": "Swal.fire({\n        title: 'Cannot delete — workflow has case history',\n        html: `\u003cp\u003e\"\u003cstrong\u003e${wf.name}\u003c/strong\u003e\" has \u003cstrong\u003e${depCount}\u003c/strong\u003e active or historical case${depCount === 1 ? '' : 's'} recorded against it.\u003c/p\u003e\u003cp style=\"margin-top:8px\"\u003eRetire it instead. Retirement stops it being used for new cases while preserving the definition, every version, all steps and the full case history.\u003c/p\u003e`,\n        icon: 'warning',\n        input: 'textarea',\n        inputLabel: 'Reason for retirement',\n        inputPlaceholder: 'Why is this workflow being retired?',\n        inputValidator: value =\u003e (value \u0026\u0026 value.trim().length \u003e= 10 ? undefined : 'Record a reason of at least 10 characters'),\n        showCancelButton: true,\n        confirmButtonText: 'Retire workflow',\n        cancelButtonText: 'Cancel',\n      })"
                    },
                    "startColumn": 25,
                    "startLine": 489
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Submitted text can run as a script in other users' browsers",
          "control_id": "LOV.IN.BROWSER_OUTPUT_ESCAPING.V1",
          "control_ids": [
            "LOV.IN.BROWSER_OUTPUT_ESCAPING.V1"
          ],
          "control_threat": "An attacker's script runs in another user's session and acts as that user.\n",
          "control_title": "Caller input is escaped before it reaches a browser",
          "finding_family_key": "src/pages/workflows/WorkflowList.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "handleDelete",
                  "kind": "function",
                  "name": "handleDelete"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/pages/workflows/WorkflowList.tsx"
                },
                "region": {
                  "endColumn": 9,
                  "endLine": 500,
                  "snippet": {
                    "text": "Swal.fire({\n        title: 'Cannot delete — workflow has case history',\n        html: `\u003cp\u003e\"\u003cstrong\u003e${wf.name}\u003c/strong\u003e\" has \u003cstrong\u003e${depCount}\u003c/strong\u003e active or historical case${depCount === 1 ? '' : 's'} recorded against it.\u003c/p\u003e\u003cp style=\"margin-top:8px\"\u003eRetire it instead. Retirement stops it being used for new cases while preserving the definition, every version, all steps and the full case history.\u003c/p\u003e`,\n        icon: 'warning',\n        input: 'textarea',\n        inputLabel: 'Reason for retirement',\n        inputPlaceholder: 'Why is this workflow being retired?',\n        inputValidator: value =\u003e (value \u0026\u0026 value.trim().length \u003e= 10 ? undefined : 'Record a reason of at least 10 characters'),\n        showCancelButton: true,\n        confirmButtonText: 'Retire workflow',\n        cancelButtonText: 'Cancel',\n      })"
                  },
                  "startColumn": 25,
                  "startLine": 489
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "3457e3b4eddcdf35f4cc569069c36f4aef10a0be38b29a3c6667c7612504acc0",
            "lovable/astImpact/v1": "e4dd77d4e8f24c913c190e7d710f01918f1dd81f6f6d654d0494c065cc1d2ac3",
            "lovable/astImpactContext/v1": "3457e3b4eddcdf35f4cc569069c36f4aef10a0be38b29a3c6667c7612504acc0",
            "lovable/astImpactSymbol/v1": "04d791611d80b1a5572b661070dfeffd1cf2ec5fb4ad8e6adf2ea5b4ed21f6d6",
            "lovable/astLocation/v1": "48a319d456e766eff3d88592c0481efcb4960eaed4b0ef77d49cf6a28b697877",
            "lovable/astOperation/v1": "63e40426f07485a35b7e24882d4037286829bb65fdd473d8b209021c86b4b3d9",
            "lovable/astSymbol/v1": "04d791611d80b1a5572b661070dfeffd1cf2ec5fb4ad8e6adf2ea5b4ed21f6d6",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "0daea07626e860272c55aeb744a3254d60e663c062603809115cfbaedbce6b18",
            "lovable/logicalLocation/v1": "0acce598cdc9a08878ea56612d2d022c30aa271b780186c780c57b15d878e12b",
            "lovable/primaryLocation/v1": "bd718f1881bd5ea17c29ba8598f5161b88b78a532330abf2a14731b68543b56b",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "packet"
          },
          "projected_from_verdict": true,
          "subject": "WorkflowList workflow-history removal prompt",
          "subject_kind": "object"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_f791bc0b636a9dba",
        "category": "access_control",
        "name": "Someone with an acknowledgement link can keep access",
        "description": "Someone with an old link can open an application acknowledgement for five minutes after application access is removed, so confidential submission details remain exposed.",
        "details": "Entry: A person with current access can request the acknowledgement download from the application page; the download action checks current application access before creating the link.\nOperation: Create a signed link to the acknowledgement document with a 300-second lifetime; its later use does not re-run the application access check.\nImpact: download_url issues a 300-second signed storage URL after only can_read_application (index.ts:181, 221) and returns it to the browser, which opens it (useSubmissionAcknowledgement.ts:84). The bearer link keeps disclosing the acknowledgement PDF after the caller's application access is revoked.\n\nLocation: application acknowledgement signed links",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-04T08:37:42.773128785Z",
        "metadata": {
          "attack_path": {
            "entry": "A person with current access can request the acknowledgement download from the application page; the download action checks current application access before creating the link.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/components/applications/SubmissionAcknowledgementPanel.tsx"
                  },
                  "region": {
                    "startColumn": 17,
                    "startLine": 190
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/application-acknowledgement/index.ts"
                  },
                  "region": {
                    "startColumn": 31,
                    "startLine": 181
                  }
                }
              }
            ],
            "impact": "download_url issues a 300-second signed storage URL after only can_read_application (index.ts:181, 221) and returns it to the browser, which opens it (useSubmissionAcknowledgement.ts:84). The bearer link keeps disclosing the acknowledgement PDF after the caller's application access is revoked.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/application-acknowledgement/index.ts"
                  },
                  "region": {
                    "endColumn": 49,
                    "endLine": 221,
                    "snippet": {
                      "text": "admin.storage\n        .from(ack.document_bucket || ACK_BUCKET)\n        .createSignedUrl(ack.document_path, 300)"
                    },
                    "startColumn": 54,
                    "startLine": 219
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/hooks/useSubmissionAcknowledgement.ts"
                  },
                  "region": {
                    "endColumn": 71,
                    "endLine": 84,
                    "snippet": {
                      "text": "window.open(res.url as string, '_blank', 'noopener,noreferrer');"
                    },
                    "startColumn": 7,
                    "startLine": 84
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Create a signed link to the acknowledgement document with a 300-second lifetime; its later use does not re-run the application access check.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/application-acknowledgement/index.ts"
                  },
                  "region": {
                    "endColumn": 49,
                    "endLine": 221,
                    "snippet": {
                      "text": "admin.storage\n        .from(ack.document_bucket || ACK_BUCKET)\n        .createSignedUrl(ack.document_path, 300)"
                    },
                    "startColumn": 54,
                    "startLine": 219
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Removed collaborators keep their access",
          "control_id": "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1",
          "control_ids": [
            "LOV.AC.IMMEDIATE_ACCESS_REVOCATION.V1"
          ],
          "control_threat": "A removed collaborator keeps access to the resource.\n",
          "control_title": "Removing access takes effect immediately",
          "finding_family_key": "src/components/applications/SubmissionAcknowledgementPanel.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/application-acknowledgement/index.ts"
                },
                "region": {
                  "endColumn": 49,
                  "endLine": 221,
                  "snippet": {
                    "text": "admin.storage\n        .from(ack.document_bucket || ACK_BUCKET)\n        .createSignedUrl(ack.document_path, 300)"
                  },
                  "startColumn": 54,
                  "startLine": 219
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astImpact/v1": "e46f26d7e1d55bdd89057fcae165ff537810a0af63623111e9090b1f0a5bff3e",
            "lovable/astImpactContext/v1": "72cbcd71f6f1f1468d0fafa5bb489b6f5243e11faee1c0b0cf3d752af8e43094",
            "lovable/astImpactSymbol/v1": "58aeaa0e97cb4e4667d38bd3bbeeebb3281bfae6cdd5e178492568fe830f9a1f",
            "lovable/astOperation/v1": "2174bc3622586a00c84318de0046497786b293acc4627b1bf1d6bef87514e112",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "d135d895c2bf424f8fb19903213a4bb946be3ed22c717ae13483805d3e369774",
            "lovable/primaryLocation/v1": "899b09c3d39f74b65f009a7b6b97e8aff3fa1bb9776833f6284f3d03f01e504a",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard"
          },
          "projected_from_verdict": true,
          "subject": "application acknowledgement signed links",
          "subject_kind": "project"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_fbba3e32a85ffdcc",
        "category": "access_control",
        "name": "A license manager can change any license status",
        "description": "Any signed-in staff member with license-action access can change another institution's license status, so a license could be revoked outside its assigned oversight.",
        "details": "Entry: An authenticated caller supplies `license_id`. Although the handler checks general workflow-action and manage-license-actions permissions, it loads the caller-selected row with the service client and does not check the caller’s authority over that particular license.\nOperation: Update the selected license’s status with the service-role client, filtered only by the caller-supplied license ID.\nImpact: The service-role update persists a new status on public.licenses for the caller-chosen license, with the same handler also inserting a license_actions row, mirroring the status onto licensees, writing a compliance audit record and dispatching a license notification event.\n\nLocation: supabase/functions/perform-license-action/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T10:11:16.135444582Z",
        "metadata": {
          "attack_path": {
            "entry": "An authenticated caller supplies `license_id`. Although the handler checks general workflow-action and manage-license-actions permissions, it loads the caller-selected row with the service client and does not check the caller’s authority over that particular license.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/perform-license-action/index.ts"
                  },
                  "region": {
                    "startColumn": 5,
                    "startLine": 97
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/perform-license-action/index.ts"
                  },
                  "region": {
                    "startColumn": 7,
                    "startLine": 117
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/perform-license-action/index.ts"
                  },
                  "region": {
                    "startColumn": 27,
                    "startLine": 70
                  }
                }
              }
            ],
            "impact": "The service-role update persists a new status on public.licenses for the caller-chosen license, with the same handler also inserting a license_actions row, mirroring the status onto licensees, writing a compliance audit record and dispatching a license notification event.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/perform-license-action/index.ts"
                  },
                  "region": {
                    "endColumn": 28,
                    "endLine": 189,
                    "snippet": {
                      "text": "admin\n      .from(\"licenses\")\n      .update({ status: new_status, updated_at: new Date().toISOString() })\n      .eq(\"id\", license.id)"
                    },
                    "startColumn": 37,
                    "startLine": 186
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/perform-license-action/index.ts"
                  },
                  "region": {
                    "endColumn": 73,
                    "endLine": 188,
                    "snippet": {
                      "text": "new Date().toISOString()"
                    },
                    "startColumn": 49,
                    "startLine": 188
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Update the selected license’s status with the service-role client, filtered only by the caller-supplied license ID.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/perform-license-action/index.ts"
                  },
                  "region": {
                    "endColumn": 28,
                    "endLine": 189,
                    "snippet": {
                      "text": "admin\n      .from(\"licenses\")\n      .update({ status: new_status, updated_at: new Date().toISOString() })\n      .eq(\"id\", license.id)"
                    },
                    "startColumn": 37,
                    "startLine": 186
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/functions/perform-license-action/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "handler",
                  "kind": "function",
                  "name": "handler"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/perform-license-action/index.ts"
                },
                "region": {
                  "endColumn": 28,
                  "endLine": 189,
                  "snippet": {
                    "text": "admin\n      .from(\"licenses\")\n      .update({ status: new_status, updated_at: new Date().toISOString() })\n      .eq(\"id\", license.id)"
                  },
                  "startColumn": 37,
                  "startLine": 186
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "be566eefbefee6ec1b631fbe38a75831544421c76ed36db13ddd34daa88c3e32",
            "lovable/astImpact/v1": "7572bed17b5795965ec77ed441112c5f995c58edf937b218f39a5e0df387ec81",
            "lovable/astImpactContext/v1": "be566eefbefee6ec1b631fbe38a75831544421c76ed36db13ddd34daa88c3e32",
            "lovable/astImpactSymbol/v1": "1fcc3f8ce4ff5183f084eac005819036d72ae30db48eb077904ab06ac1609960",
            "lovable/astLocation/v1": "c20688657d58fb5ecad0f906f65279a4b40955a7b4b72c9b6cf649f2bb6b2fde",
            "lovable/astOperation/v1": "9e4736f58d9ba4854a7e136d0e08c6b1de9738f4d8fe6a4f6764c0149c347cee",
            "lovable/astSymbol/v1": "1fcc3f8ce4ff5183f084eac005819036d72ae30db48eb077904ab06ac1609960",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "72c935f13cba752eb8e4ad824f5a905f35fa4202cc140a06e69839a781b8d0a1",
            "lovable/logicalLocation/v1": "b103529e50b61e42fa989faf345ec506dfed305769a4db621c03ff3efc8033e1",
            "lovable/previousFindingRecheck/v1": "lov_finding_fbba3e32a85ffdcc",
            "lovable/previousFindingRediscovered/v1": "true",
            "lovable/previousScanIdentity/v1": "lov_finding_fbba3e32a85ffdcc",
            "lovable/primaryLocation/v1": "587973fedeb76cf789c7fbd318c9e3b555f313a91281261ef93cf9f7c088921a",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/perform-license-action/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "PUBLIC_DATA_EXPOSURE",
        "internal_id": "lov_finding_fd3cf4ae26ffc3d2",
        "category": "access_control",
        "name": "Anyone can check whether an email is already in use",
        "description": "Anyone can test email addresses against the public registration form and learn which ones already have an account, so the identity of registered users can be probed.",
        "details": "Entry: Anyone supplies an email in the public registration request; the function uses it to look up existing registration records, then returns a distinct response when a match exists.\nOperation: Query existing registrations by the request-supplied email using privileged access.\nImpact: Service-role ilike lookups over registrations/profiles plus check_primary_user_email_exists drive a distinct PRIMARY_USER_EMAIL_EXISTS response, letting an anonymous caller probe whether addresses exist and, with % patterns, whether any address in a domain exists; no row content or credential is returned.\n\nLocation: supabase/functions/register-pre-licensee/index.ts",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T10:41:48.368863101Z",
        "metadata": {
          "attack_path": {
            "entry": "Anyone supplies an email in the public registration request; the function uses it to look up existing registration records, then returns a distinct response when a match exists.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/register-pre-licensee/index.ts"
                  },
                  "region": {
                    "startColumn": 7,
                    "startLine": 25
                  }
                }
              }
            ],
            "impact": "Service-role ilike lookups over registrations/profiles plus check_primary_user_email_exists drive a distinct PRIMARY_USER_EMAIL_EXISTS response, letting an anonymous caller probe whether addresses exist and, with % patterns, whether any address in a domain exists; no row content or credential is returned.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/register-pre-licensee/index.ts"
                  },
                  "region": {
                    "endColumn": 20,
                    "endLine": 176,
                    "snippet": {
                      "text": "supabaseAdmin\n          .from(\"registrations\")\n          .select(\"id\")\n          .ilike(\"email\", normalizedEmail)\n          .limit(1)"
                    },
                    "startColumn": 9,
                    "startLine": 172
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/register-pre-licensee/index.ts"
                  },
                  "region": {
                    "endColumn": 12,
                    "endLine": 192,
                    "snippet": {
                      "text": "return new Response(JSON.stringify({\n          error: \"This email is already registered. Please use a different email.\",\n          code: \"PRIMARY_USER_EMAIL_EXISTS\",\n        }), {\n          status: 200,\n          headers: { ...corsHeaders, \"Content-Type\": \"application/json\" },\n        });"
                    },
                    "startColumn": 9,
                    "startLine": 186
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "Query existing registrations by the request-supplied email using privileged access.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "supabase/functions/register-pre-licensee/index.ts"
                  },
                  "region": {
                    "endColumn": 20,
                    "endLine": 176,
                    "snippet": {
                      "text": "supabaseAdmin\n          .from(\"registrations\")\n          .select(\"id\")\n          .ilike(\"email\", normalizedEmail)\n          .limit(1)"
                    },
                    "startColumn": 9,
                    "startLine": 172
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Some actions can reach other users' records",
          "control_id": "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1",
          "control_ids": [
            "LOV.AC.DATABASE_OWNERSHIP_ENFORCEMENT.V1"
          ],
          "control_threat": "Privileged code acts on another user's row or file through a caller-chosen identifier, including one persisted in a caller-owned record.\n",
          "control_title": "Privileged data and file access honours the caller's authority",
          "finding_family_key": "supabase/functions/register-pre-licensee/index.ts",
          "finding_family_kind": "handler",
          "locations": [
            {
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "supabase/functions/register-pre-licensee/index.ts"
                },
                "region": {
                  "endColumn": 20,
                  "endLine": 176,
                  "snippet": {
                    "text": "supabaseAdmin\n          .from(\"registrations\")\n          .select(\"id\")\n          .ilike(\"email\", normalizedEmail)\n          .limit(1)"
                  },
                  "startColumn": 9,
                  "startLine": 172
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astOperation/v1": "7dccaa54c32b0c7826650f2bd338adafe2f4d23b9e43a2fce6c7b24c61931da8",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "b05fa2bae85607ef87c024e560dddb3f0e7ac939581ed4bf4c60e0ed92b3c466",
            "lovable/previousFindingRecheck/v1": "lov_finding_fd3cf4ae26ffc3d2",
            "lovable/previousScanIdentity/v1": "lov_finding_fd3cf4ae26ffc3d2",
            "lovable/primaryLocation/v1": "d987ae3c4cb3855890f63aee362beb74ff745ff4f1fc3d6231f962d1362e8aae",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "supabase/functions/register-pre-licensee/index.ts",
          "subject_kind": "function"
        }
      },
      {
        "id": "CLIENT_SIDE_AUTH",
        "internal_id": "lov_finding_fdb66b4326d548c6",
        "category": "account_security",
        "name": "Examination viewers can read other domains' cases",
        "description": "A workspace member with examination-view access on an entity can read that entity's cases from every supervisory domain, so case details leak across domain teams.",
        "details": "Entry: A signed-in member with inspection or prudential viewing rights controls the examination id in the route; the route gate selects the target record's domain module, but the database read accepts the member's inspection or prudential permission instead.\nOperation: The examination workspace reads the full record by the user-controlled id.\nImpact: useExamination selects '*' from public.examinations by caller-supplied id; the read policy only calls can_read_examination(auth.uid(), entity_id), which accepts inspection_management.view or prudential_supervision.view plus entity assignment with no domain_code check, so AML/conduct case rows return to staff the domain route gate denies.\n\nLocation: src/routes/ExaminationDomainRoute.tsx",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-12-03T12:07:29.410706032Z",
        "metadata": {
          "attack_path": {
            "entry": "A signed-in member with inspection or prudential viewing rights controls the examination id in the route; the route gate selects the target record's domain module, but the database read accepts the member's inspection or prudential permission instead.",
            "entry_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/routes/ExaminationDomainRoute.tsx"
                  },
                  "region": {
                    "endColumn": 58,
                    "endLine": 94,
                    "startColumn": 3,
                    "startLine": 84
                  }
                }
              },
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/routes/ExaminationDomainRoute.tsx"
                  },
                  "region": {
                    "endColumn": 4,
                    "endLine": 75,
                    "startColumn": 1,
                    "startLine": 65
                  }
                }
              }
            ],
            "impact": "useExamination selects '*' from public.examinations by caller-supplied id; the read policy only calls can_read_examination(auth.uid(), entity_id), which accepts inspection_management.view or prudential_supervision.view plus entity assignment with no domain_code check, so AML/conduct case rows return to staff the domain route gate denies.",
            "impact_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/hooks/useExaminations.ts"
                  },
                  "region": {
                    "endColumn": 94,
                    "endLine": 143,
                    "snippet": {
                      "text": "sb.from('examinations').select('*').eq('id', id).single()"
                    },
                    "startColumn": 37,
                    "startLine": 143
                  }
                }
              }
            ],
            "kind": "source_code",
            "operation": "The examination workspace reads the full record by the user-controlled id.",
            "operation_kind": "call",
            "operation_locations": [
              {
                "physicalLocation": {
                  "artifactLocation": {
                    "uri": "src/hooks/useExaminations.ts"
                  },
                  "region": {
                    "endColumn": 94,
                    "endLine": 143,
                    "snippet": {
                      "text": "sb.from('examinations').select('*').eq('id', id).single()"
                    },
                    "startColumn": 37,
                    "startLine": 143
                  }
                }
              }
            ],
            "version": 2
          },
          "control_family_title": "Gated content or actions can be reached without passing the gate",
          "control_id": "LOV.AUTH.SERVER_ENFORCED_SHARED_PASSWORD.V1",
          "control_ids": [
            "LOV.AUTH.SERVER_ENFORCED_SHARED_PASSWORD.V1"
          ],
          "control_threat": "A visitor or lower-privilege user bypasses the displayed gate, reads its content from browser assets, or invokes the gated action directly without obtaining the authority the gate requires.\n",
          "control_title": "Sign-in, PIN, and password gates protect the content and actions themselves",
          "finding_family_key": "src/routes/ExaminationDomainRoute.tsx",
          "finding_family_kind": "handler",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "queryFn",
                  "kind": "method",
                  "name": "queryFn"
                }
              ],
              "physicalLocation": {
                "artifactLocation": {
                  "uri": "src/hooks/useExaminations.ts"
                },
                "region": {
                  "endColumn": 94,
                  "endLine": 143,
                  "snippet": {
                    "text": "sb.from('examinations').select('*').eq('id', id).single()"
                  },
                  "startColumn": 37,
                  "startLine": 143
                }
              }
            }
          ],
          "partialFingerprints": {
            "lovable/astContext/v1": "fe2dfeafa454157f36d26643e0daa9577e7486503c3e7665c0ca8bc2a65869a4",
            "lovable/astImpact/v1": "18d0f971d11c614872f0acc8cf3f27d671a9f084e2fbc384713a1920ac51bf16",
            "lovable/astImpactContext/v1": "fe2dfeafa454157f36d26643e0daa9577e7486503c3e7665c0ca8bc2a65869a4",
            "lovable/astImpactSymbol/v1": "2e3172b7d4f652e62cb0d39c02cdd694fd09ccf0c62e1616bba0ef81eb6deb83",
            "lovable/astLocation/v1": "a2609ff177cfee8390e26166338886db4908d7cd58b9c88f52c2976029b209b0",
            "lovable/astOperation/v1": "a8ecd67d05879425eb442dfcf6852d2f7e64f478e9625cdd2821b6279afa27a0",
            "lovable/astSymbol/v1": "2e3172b7d4f652e62cb0d39c02cdd694fd09ccf0c62e1616bba0ef81eb6deb83",
            "lovable/authoredAccessMode/v2": "public",
            "lovable/contentLocation/v1": "829c13ce88d324eb6050b56ee88a660a90967b6d2924332f41e8b81efe6fe88e",
            "lovable/logicalLocation/v1": "b64cb1b4e543997afe69bc39083c29db7fbd0cfb442aaa0f57f7fb8be792a3c2",
            "lovable/previousFindingRecheck/v1": "lov_finding_fdb66b4326d548c6",
            "lovable/previousScanIdentity/v1": "lov_finding_fdb66b4326d548c6",
            "lovable/primaryLocation/v1": "108364aa0b387b196adf08e5fe3539e237d03412f6652acf0915aef09c14daf0",
            "lovable/verificationConfirmed/v1": "true",
            "lovable/verificationEffort/v1": "standard",
            "lovable/verifiedPreviousResolutionSnapshot/v1": "b19c8b09-98bc-4abf-a725-77b9f76bc656"
          },
          "projected_from_verdict": true,
          "subject": "src/routes/ExaminationDomainRoute.tsx",
          "subject_kind": "file"
        }
      }
    ],
    "scanner_name": "agent_security_v2",
    "timestamp": "2026-12-04T08:37:42.773128785Z",
    "up_to_date": false,
    "version": "1.95"
  },
  "app_mcp": {
    "completion_status": "complete",
    "findings": [],
    "scanner_name": "app_mcp",
    "timestamp": "2026-12-04T08:37:42.773128785Z",
    "up_to_date": false,
    "version": "1.0"
  },
  "app_mcp_deep": {
    "completion_status": "complete",
    "findings": [],
    "scanner_name": "app_mcp_deep",
    "timestamp": "2026-12-03T09:03:14.434020681Z",
    "up_to_date": false,
    "version": "1.2"
  },
  "lov_pgscan": {
    "completion_status": "complete",
    "findings": [
      {
        "id": "DB_CONFIG",
        "internal_id": "lov_db_function_definer_executable_v1_300d6010b2bb4c75",
        "category": "access_control",
        "name": "Caller input shapes the commands rule_inventory_search runs",
        "description": "The function rule_inventory_search assembles database commands from what whoever signs up passes in, so a crafted value can change what it runs.",
        "details": "Function public.rule_inventory_search(text, text, text, text, text, text, text, text, timestamptz, timestamptz, text, text, int4, int4) is SECURITY DEFINER and authenticated can EXECUTE it, so it runs with its owner's privileges and bypasses row level security for every caller. Its body runs EXECUTE on SQL assembled at run time. If your app calls it from client code, make it SECURITY INVOKER and add the table access rules it needs, or make it answer only about the signed-in user (auth.uid()). If only server-side code (edge functions, the service role) calls it, or nothing does, revoke client access: REVOKE EXECUTE ON FUNCTION public.rule_inventory_search(text, text, text, text, text, text, text, text, timestamptz, timestamptz, text, text, int4, int4) FROM PUBLIC, anon, authenticated; Stop building SQL from caller input. Keep it only if everyone it is open to is meant to get this result.\n\nLocation: public|rule_inventory_search|text,text,text,text,text,text,text,text,timestamptz,timestamptz,text,text,int4,int4",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-11-24T08:25:47.988987286Z",
        "metadata": {
          "affected_action": "rule_inventory_search(text,text,text,text,text,text,text,text,timestamptz,timestamptz,text,text,int4,int4)",
          "control_id": "LOV.DB.FUNCTION_DEFINER_EXECUTABLE.V1",
          "control_threat": "These functions run with their owner's access and build the commands they run as they go, so a crafted input or a stored row can make them read or change data your access rules would block.\n",
          "control_title": "Some database functions run commands they build as the owner",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "rule_inventory_search(text,text,text,text,text,text,text,text,timestamptz,timestamptz,text,text,int4,int4)",
                  "kind": "function"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "error",
          "subject": "public|rule_inventory_search|text,text,text,text,text,text,text,text,timestamptz,timestamptz,text,text,int4,int4",
          "subject_kind": "function",
          "triage_context": "60ab6765eff4a0af",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "DB_CONFIG",
        "internal_id": "lov_db_function_definer_executable_v1_577e6bceffc16b33",
        "category": "access_control",
        "name": "Caller input shapes the commands config_retire runs",
        "description": "The function config_retire assembles database commands from what whoever signs up passes in, so a crafted value can change what it runs.",
        "details": "Function public.config_retire(text, uuid, text, bool) is SECURITY DEFINER and authenticated can EXECUTE it, so it runs with its owner's privileges and bypasses row level security for every caller. Its body runs EXECUTE on SQL assembled at run time. If your app calls it from client code, make it SECURITY INVOKER and add the table access rules it needs, or make it answer only about the signed-in user (auth.uid()). If only server-side code (edge functions, the service role) calls it, or nothing does, revoke client access: REVOKE EXECUTE ON FUNCTION public.config_retire(text, uuid, text, bool) FROM PUBLIC, anon, authenticated; Stop building SQL from caller input. Keep it only if everyone it is open to is meant to get this result.\n\nLocation: public|config_retire|text,uuid,text,bool",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-11-24T08:25:47.988987286Z",
        "metadata": {
          "affected_action": "config_retire(text,uuid,text,bool)",
          "control_id": "LOV.DB.FUNCTION_DEFINER_EXECUTABLE.V1",
          "control_threat": "These functions run with their owner's access and build the commands they run as they go, so a crafted input or a stored row can make them read or change data your access rules would block.\n",
          "control_title": "Some database functions run commands they build as the owner",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "config_retire(text,uuid,text,bool)",
                  "kind": "function"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "error",
          "subject": "public|config_retire|text,uuid,text,bool",
          "subject_kind": "function",
          "triage_context": "7c0e85aaf33fe52c",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "DB_CONFIG",
        "internal_id": "lov_db_function_definer_executable_v1_63e69db2a2bf13fe",
        "category": "access_control",
        "name": "Caller input shapes the commands a database function runs",
        "description": "This database function assembles database commands from what whoever signs up passes in, so a crafted value can change what it runs.",
        "details": "Function public.rdm_retire_metadata(text, uuid, uuid) is SECURITY DEFINER and authenticated can EXECUTE it, so it runs with its owner's privileges and bypasses row level security for every caller. Its body runs EXECUTE on SQL assembled at run time. If your app calls it from client code, make it SECURITY INVOKER and add the table access rules it needs, or make it answer only about the signed-in user (auth.uid()). If only server-side code (edge functions, the service role) calls it, or nothing does, revoke client access: REVOKE EXECUTE ON FUNCTION public.rdm_retire_metadata(text, uuid, uuid) FROM PUBLIC, anon, authenticated; Stop building SQL from caller input. Keep it only if everyone it is open to is meant to get this result.\n\nLocation: public|rdm_retire_metadata|text,uuid,uuid",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-11-24T08:25:47.988987286Z",
        "metadata": {
          "affected_action": "rdm_retire_metadata(text,uuid,uuid)",
          "control_id": "LOV.DB.FUNCTION_DEFINER_EXECUTABLE.V1",
          "control_threat": "These functions run with their owner's access and build the commands they run as they go, so a crafted input or a stored row can make them read or change data your access rules would block.\n",
          "control_title": "Some database functions run commands they build as the owner",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "rdm_retire_metadata(text,uuid,uuid)",
                  "kind": "function"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "error",
          "subject": "public|rdm_retire_metadata|text,uuid,uuid",
          "subject_kind": "function",
          "triage_context": "abb0a08fe562d40d",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "DB_CONFIG",
        "internal_id": "lov_db_function_definer_executable_v1_85b6eeeabad8ddc4",
        "category": "access_control",
        "name": "Caller input shapes the commands a database function runs",
        "description": "This database function assembles database commands from what whoever signs up passes in, so a crafted value can change what it runs.",
        "details": "Function public.rdm_save_metadata(text, jsonb, uuid) is SECURITY DEFINER and authenticated can EXECUTE it, so it runs with its owner's privileges and bypasses row level security for every caller. Its body runs EXECUTE on SQL assembled at run time. If your app calls it from client code, make it SECURITY INVOKER and add the table access rules it needs, or make it answer only about the signed-in user (auth.uid()). If only server-side code (edge functions, the service role) calls it, or nothing does, revoke client access: REVOKE EXECUTE ON FUNCTION public.rdm_save_metadata(text, jsonb, uuid) FROM PUBLIC, anon, authenticated; Stop building SQL from caller input. Keep it only if everyone it is open to is meant to get this result.\n\nLocation: public|rdm_save_metadata|text,jsonb,uuid",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-11-24T08:25:47.988987286Z",
        "metadata": {
          "affected_action": "rdm_save_metadata(text,jsonb,uuid)",
          "control_id": "LOV.DB.FUNCTION_DEFINER_EXECUTABLE.V1",
          "control_threat": "These functions run with their owner's access and build the commands they run as they go, so a crafted input or a stored row can make them read or change data your access rules would block.\n",
          "control_title": "Some database functions run commands they build as the owner",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "rdm_save_metadata(text,jsonb,uuid)",
                  "kind": "function"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "error",
          "subject": "public|rdm_save_metadata|text,jsonb,uuid",
          "subject_kind": "function",
          "triage_context": "b20e288c73d5a05c",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "DB_CONFIG",
        "internal_id": "lov_db_function_definer_executable_v1_a084a0b2f16c58bd",
        "category": "access_control",
        "name": "Caller input shapes the commands config_save runs",
        "description": "The function config_save assembles database commands from what whoever signs up passes in, so a crafted value can change what it runs.",
        "details": "Function public.config_save(text, jsonb, uuid, text) is SECURITY DEFINER and authenticated can EXECUTE it, so it runs with its owner's privileges and bypasses row level security for every caller. Its body runs EXECUTE on SQL assembled at run time. If your app calls it from client code, make it SECURITY INVOKER and add the table access rules it needs, or make it answer only about the signed-in user (auth.uid()). If only server-side code (edge functions, the service role) calls it, or nothing does, revoke client access: REVOKE EXECUTE ON FUNCTION public.config_save(text, jsonb, uuid, text) FROM PUBLIC, anon, authenticated; Stop building SQL from caller input. Keep it only if everyone it is open to is meant to get this result.\n\nLocation: public|config_save|text,jsonb,uuid,text",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-11-24T08:25:47.988987286Z",
        "metadata": {
          "affected_action": "config_save(text,jsonb,uuid,text)",
          "control_id": "LOV.DB.FUNCTION_DEFINER_EXECUTABLE.V1",
          "control_threat": "These functions run with their owner's access and build the commands they run as they go, so a crafted input or a stored row can make them read or change data your access rules would block.\n",
          "control_title": "Some database functions run commands they build as the owner",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "config_save(text,jsonb,uuid,text)",
                  "kind": "function"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "error",
          "subject": "public|config_save|text,jsonb,uuid,text",
          "subject_kind": "function",
          "triage_context": "5efee0d557efdb6e",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "DB_CONFIG",
        "internal_id": "lov_db_function_definer_executable_v1_a68532a04a7bfefb",
        "category": "access_control",
        "name": "Caller input shapes the commands a database function runs",
        "description": "This database function assembles database commands from what whoever signs up passes in, so a crafted value can change what it runs.",
        "details": "Function public.rdm_delete_metadata(text, uuid, uuid) is SECURITY DEFINER and authenticated can EXECUTE it, so it runs with its owner's privileges and bypasses row level security for every caller. Its body runs EXECUTE on SQL assembled at run time. If your app calls it from client code, make it SECURITY INVOKER and add the table access rules it needs, or make it answer only about the signed-in user (auth.uid()). If only server-side code (edge functions, the service role) calls it, or nothing does, revoke client access: REVOKE EXECUTE ON FUNCTION public.rdm_delete_metadata(text, uuid, uuid) FROM PUBLIC, anon, authenticated; Stop building SQL from caller input. Keep it only if everyone it is open to is meant to get this result.\n\nLocation: public|rdm_delete_metadata|text,uuid,uuid",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-11-24T08:25:47.988987286Z",
        "metadata": {
          "affected_action": "rdm_delete_metadata(text,uuid,uuid)",
          "control_id": "LOV.DB.FUNCTION_DEFINER_EXECUTABLE.V1",
          "control_threat": "These functions run with their owner's access and build the commands they run as they go, so a crafted input or a stored row can make them read or change data your access rules would block.\n",
          "control_title": "Some database functions run commands they build as the owner",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "rdm_delete_metadata(text,uuid,uuid)",
                  "kind": "function"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "error",
          "subject": "public|rdm_delete_metadata|text,uuid,uuid",
          "subject_kind": "function",
          "triage_context": "959f1819a3b43240",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "DB_CONFIG",
        "internal_id": "lov_db_function_definer_executable_v1_b367d64fa7a99c4e",
        "category": "access_control",
        "name": "Caller input shapes the commands a database function runs",
        "description": "This database function assembles database commands from what whoever signs up passes in, so a crafted value can change what it runs.",
        "details": "Function public.rdm_promote_default_policy(text, uuid) is SECURITY DEFINER and authenticated can EXECUTE it, so it runs with its owner's privileges and bypasses row level security for every caller. Its body runs EXECUTE on SQL assembled at run time. If your app calls it from client code, make it SECURITY INVOKER and add the table access rules it needs, or make it answer only about the signed-in user (auth.uid()). If only server-side code (edge functions, the service role) calls it, or nothing does, revoke client access: REVOKE EXECUTE ON FUNCTION public.rdm_promote_default_policy(text, uuid) FROM PUBLIC, anon, authenticated; Stop building SQL from caller input. Keep it only if everyone it is open to is meant to get this result.\n\nLocation: public|rdm_promote_default_policy|text,uuid",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-11-24T08:25:47.988987286Z",
        "metadata": {
          "affected_action": "rdm_promote_default_policy(text,uuid)",
          "control_id": "LOV.DB.FUNCTION_DEFINER_EXECUTABLE.V1",
          "control_threat": "These functions run with their owner's access and build the commands they run as they go, so a crafted input or a stored row can make them read or change data your access rules would block.\n",
          "control_title": "Some database functions run commands they build as the owner",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "rdm_promote_default_policy(text,uuid)",
                  "kind": "function"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "error",
          "subject": "public|rdm_promote_default_policy|text,uuid",
          "subject_kind": "function",
          "triage_context": "417dd25383770be8",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "DB_CONFIG",
        "internal_id": "lov_db_function_definer_executable_v1_bdd9f729a2c1a7ca",
        "category": "access_control",
        "name": "Caller input shapes the commands config_delete runs",
        "description": "The function config_delete assembles database commands from what whoever signs up passes in, so a crafted value can change what it runs.",
        "details": "Function public.config_delete(text, uuid, text) is SECURITY DEFINER and authenticated can EXECUTE it, so it runs with its owner's privileges and bypasses row level security for every caller. Its body runs EXECUTE on SQL assembled at run time. If your app calls it from client code, make it SECURITY INVOKER and add the table access rules it needs, or make it answer only about the signed-in user (auth.uid()). If only server-side code (edge functions, the service role) calls it, or nothing does, revoke client access: REVOKE EXECUTE ON FUNCTION public.config_delete(text, uuid, text) FROM PUBLIC, anon, authenticated; Stop building SQL from caller input. Keep it only if everyone it is open to is meant to get this result.\n\nLocation: public|config_delete|text,uuid,text",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-11-24T08:25:47.988987286Z",
        "metadata": {
          "affected_action": "config_delete(text,uuid,text)",
          "control_id": "LOV.DB.FUNCTION_DEFINER_EXECUTABLE.V1",
          "control_threat": "These functions run with their owner's access and build the commands they run as they go, so a crafted input or a stored row can make them read or change data your access rules would block.\n",
          "control_title": "Some database functions run commands they build as the owner",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "config_delete(text,uuid,text)",
                  "kind": "function"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "error",
          "subject": "public|config_delete|text,uuid,text",
          "subject_kind": "function",
          "triage_context": "02e3a7dd98f8344d",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "DB_CONFIG",
        "internal_id": "lov_db_function_definer_executable_v1_d5584b59f93e0f5f",
        "category": "access_control",
        "name": "Stored data decides which commands accept_review_suggestion runs",
        "description": "The function accept_review_suggestion runs database commands it assembles from stored rows, and whoever signs up can call it.",
        "details": "Function public.accept_review_suggestion(uuid) is SECURITY DEFINER and authenticated can EXECUTE it, so it runs with its owner's privileges and bypasses row level security for every caller. Its body runs EXECUTE on SQL assembled at run time. If your app calls it from client code, make it SECURITY INVOKER and add the table access rules it needs, or make it answer only about the signed-in user (auth.uid()). If only server-side code (edge functions, the service role) calls it, or nothing does, revoke client access: REVOKE EXECUTE ON FUNCTION public.accept_review_suggestion(uuid) FROM PUBLIC, anon, authenticated; Do not run SQL read from table rows with the owner's privileges. Keep it only if everyone it is open to is meant to get this result.\n\nLocation: public|accept_review_suggestion|uuid",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-11-24T08:25:47.988987286Z",
        "metadata": {
          "affected_action": "accept_review_suggestion(uuid)",
          "control_id": "LOV.DB.FUNCTION_DEFINER_EXECUTABLE.V1",
          "control_threat": "These functions run with their owner's access and build the commands they run as they go, so a crafted input or a stored row can make them read or change data your access rules would block.\n",
          "control_title": "Some database functions run commands they build as the owner",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "accept_review_suggestion(uuid)",
                  "kind": "function"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "error",
          "subject": "public|accept_review_suggestion|uuid",
          "subject_kind": "function",
          "triage_context": "5d5cc010aaace574",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_008d67e2cf13bc95",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in fee_configurations",
        "description": "An access rule on fee_configurations lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Anyone can read fees\" on table public.fee_configurations: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|fee_configurations",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "fee_configurations",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "fee_configurations",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|fee_configurations",
          "subject_kind": "table",
          "triage_context": "c44a7e6203d12426",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_07cec7488bc459a7",
        "category": "exposed_data",
        "name": "Anyone can read every record in regulated_activity_catalogue",
        "description": "An access rule on regulated_activity_catalogue lets anyone read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"regulated_activity_read\" on table public.regulated_activity_catalogue: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|regulated_activity_catalogue",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "regulated_activity_catalogue",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "regulated_activity_catalogue",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|regulated_activity_catalogue",
          "subject_kind": "table",
          "triage_context": "7706c38fbb2af29b",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_095a76bc73c35027",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in this table",
        "description": "An access rule on application_workflow_vocabulary lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Signed-in users can read the workflow vocabulary\" on table public.application_workflow_vocabulary: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|application_workflow_vocabulary",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "application_workflow_vocabulary",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "application_workflow_vocabulary",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|application_workflow_vocabulary",
          "subject_kind": "table",
          "triage_context": "b79cd184f44f7684",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_15863201b8b88e03",
        "category": "exposed_data",
        "name": "Anyone can read every record in complaint_public_intake_config",
        "description": "An access rule on complaint_public_intake_config lets anyone read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"cpic_public_read\" on table public.complaint_public_intake_config: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|complaint_public_intake_config",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "complaint_public_intake_config",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "complaint_public_intake_config",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|complaint_public_intake_config",
          "subject_kind": "table",
          "triage_context": "8b510a70fe17735c",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_15b52eec0c9e1577",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in field_conditions",
        "description": "An access rule on field_conditions lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Anyone reads field conditions\" on table public.field_conditions: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|field_conditions",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "field_conditions",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "field_conditions",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|field_conditions",
          "subject_kind": "table",
          "triage_context": "0bd2a4cad9d71e5b",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_1e845341fea6da4f",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in fee_rules",
        "description": "An access rule on fee_rules lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Anyone reads fee rules\" on table public.fee_rules: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|fee_rules",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "fee_rules",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "fee_rules",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|fee_rules",
          "subject_kind": "table",
          "triage_context": "c1a12384100ef0f7",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_21d56cfd3cb34cbb",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in report_option_sets",
        "description": "An access rule on report_option_sets lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"report_option_sets read\" on table public.report_option_sets: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|report_option_sets",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "report_option_sets",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "report_option_sets",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|report_option_sets",
          "subject_kind": "table",
          "triage_context": "b1c1440c0bf6c294",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_24b76a26d7369439",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in regulators",
        "description": "An access rule on regulators lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Authenticated users can read regulators\" on table public.regulators: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|regulators",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "regulators",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "regulators",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|regulators",
          "subject_kind": "table",
          "triage_context": "87ee64b352e82aaa",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_299780c8751ae49d",
        "category": "exposed_data",
        "name": "Anyone can read every record in complaint_intake_rules",
        "description": "An access rule on complaint_intake_rules lets anyone read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"intake_rules_read_all\" on table public.complaint_intake_rules: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|complaint_intake_rules",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "complaint_intake_rules",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "complaint_intake_rules",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|complaint_intake_rules",
          "subject_kind": "table",
          "triage_context": "dc638f3c5694ad6d",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_330f770a74eaa1f3",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in forms",
        "description": "An access rule on forms lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Authenticated read forms\" on table public.forms: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|forms",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "forms",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "forms",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|forms",
          "subject_kind": "table",
          "triage_context": "d356fd17074a2feb",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_37543379d1d303f5",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in sub_sectors",
        "description": "An access rule on sub_sectors lets whoever signs up read every record in it, with no limit on which ones they can see. The technical details list 1 more.",
        "details": "Policy \"Authenticated read sub_sectors\" on table public.sub_sectors: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nPolicy \"Public read sub_sectors\" on table public.sub_sectors: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|sub_sectors",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "sub_sectors",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "sub_sectors",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|sub_sectors",
          "subject_kind": "table",
          "triage_context": "87a0b1fb19c1aca4",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_3b0deacebf90231c",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in this table",
        "description": "An access rule on onboarding_stage_catalogue lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"onboarding_stage_catalogue_read\" on table public.onboarding_stage_catalogue: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|onboarding_stage_catalogue",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "onboarding_stage_catalogue",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "onboarding_stage_catalogue",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|onboarding_stage_catalogue",
          "subject_kind": "table",
          "triage_context": "045dd1a9ef5898c7",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_499c2310de54a5a3",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in currencies",
        "description": "An access rule on currencies lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"currencies readable\" on table public.currencies: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|currencies",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "currencies",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "currencies",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|currencies",
          "subject_kind": "table",
          "triage_context": "f42b9e7054ef6a67",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_4f89d2d92eaf9475",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in return_configurations",
        "description": "An access rule on return_configurations lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"return_configurations_read\" on table public.return_configurations: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|return_configurations",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "return_configurations",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "return_configurations",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|return_configurations",
          "subject_kind": "table",
          "triage_context": "d992657005351393",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_4f9edef280e8b677",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in form_versions",
        "description": "An access rule on form_versions lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Anyone reads form versions\" on table public.form_versions: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|form_versions",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "form_versions",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "form_versions",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|form_versions",
          "subject_kind": "table",
          "triage_context": "8e7a6fde5799c2f8",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_5361f70dbf7d0145",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in categories",
        "description": "An access rule on categories lets whoever signs up read every record in it, with no limit on which ones they can see. The technical details list 1 more.",
        "details": "Policy \"Authenticated read categories\" on table public.categories: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nPolicy \"Public read categories\" on table public.categories: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|categories",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "categories",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "categories",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|categories",
          "subject_kind": "table",
          "triage_context": "39b3ed024cfa31b8",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_577081c699ae78b9",
        "category": "exposed_data",
        "name": "Anyone can read every record in sectors",
        "description": "An access rule on sectors lets anyone read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Anyone can read sectors\" on table public.sectors: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|sectors",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "sectors",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "sectors",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|sectors",
          "subject_kind": "table",
          "triage_context": "cd1bbfe2f5a62e09",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_58480a0c68fbacb2",
        "category": "exposed_data",
        "name": "Anyone can read every record in registry_publication_policies",
        "description": "An access rule on registry_publication_policies lets anyone read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"rpp_read\" on table public.registry_publication_policies: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|registry_publication_policies",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "registry_publication_policies",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "registry_publication_policies",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|registry_publication_policies",
          "subject_kind": "table",
          "triage_context": "8cd4893ceaaefc9e",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_5b5f5522ead75d2a",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in document_categories",
        "description": "An access rule on document_categories lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"document_categories_read\" on table public.document_categories: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|document_categories",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T13:04:57.796214715Z",
        "metadata": {
          "affected_action": "document_categories",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "document_categories",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|document_categories",
          "subject_kind": "table",
          "triage_context": "917bd8e79a1babce",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_6112a54414f95c90",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in form_fields",
        "description": "An access rule on form_fields lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Anyone reads form fields\" on table public.form_fields: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|form_fields",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "form_fields",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "form_fields",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|form_fields",
          "subject_kind": "table",
          "triage_context": "8c26a7159e5f651d",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_685d6e1845b87f7d",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in countries",
        "description": "An access rule on countries lets whoever signs up read every record in it, with no limit on which ones they can see. The technical details list 1 more.",
        "details": "Policy \"Auth read countries\" on table public.countries: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nPolicy \"Public read countries\" on table public.countries: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|countries",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "countries",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "countries",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|countries",
          "subject_kind": "table",
          "triage_context": "9d2052404624ae26",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_68a1be6402faa6f9",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in sector_alias_map",
        "description": "An access rule on sector_alias_map lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Authenticated users can read sector alias map\" on table public.sector_alias_map: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|sector_alias_map",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "sector_alias_map",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "sector_alias_map",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|sector_alias_map",
          "subject_kind": "table",
          "triage_context": "732bd715d41b681e",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_6a087236f3047c35",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in return_templates",
        "description": "An access rule on return_templates lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"return_templates_read\" on table public.return_templates: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|return_templates",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "return_templates",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "return_templates",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|return_templates",
          "subject_kind": "table",
          "triage_context": "2092b754e32dffd1",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_7280da42b0cb0328",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in late_fee_penalty_tiers",
        "description": "An access rule on late_fee_penalty_tiers lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Auth read penalty tiers\" on table public.late_fee_penalty_tiers: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|late_fee_penalty_tiers",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "late_fee_penalty_tiers",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "late_fee_penalty_tiers",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|late_fee_penalty_tiers",
          "subject_kind": "table",
          "triage_context": "b7f682c429ca4faa",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_72f9bb6c5fd8aa29",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in this table",
        "description": "An access rule on business_calendar_profiles lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Authenticated read calendar profiles\" on table public.business_calendar_profiles: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|business_calendar_profiles",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "business_calendar_profiles",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "business_calendar_profiles",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|business_calendar_profiles",
          "subject_kind": "table",
          "triage_context": "56c220190ff9bd77",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_770f453f11d023f5",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in prudential_thresholds",
        "description": "An access rule on prudential_thresholds lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"prudential_thresholds_read\" on table public.prudential_thresholds: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|prudential_thresholds",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "prudential_thresholds",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "prudential_thresholds",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|prudential_thresholds",
          "subject_kind": "table",
          "triage_context": "5801cf1fdaa5c52c",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_7a92da5601b1d544",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in this table",
        "description": "An access rule on business_calendar_holidays lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Authenticated read holidays\" on table public.business_calendar_holidays: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|business_calendar_holidays",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "business_calendar_holidays",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "business_calendar_holidays",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|business_calendar_holidays",
          "subject_kind": "table",
          "triage_context": "088e75a615263252",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_806ee8aab6f1d254",
        "category": "exposed_data",
        "name": "Anyone can read every record in common_sector_families",
        "description": "An access rule on common_sector_families lets anyone read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"common_sector_families_read\" on table public.common_sector_families: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|common_sector_families",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "common_sector_families",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "common_sector_families",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|common_sector_families",
          "subject_kind": "table",
          "triage_context": "cafd15f8771ff103",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_827df33a01f5e0c5",
        "category": "exposed_data",
        "name": "Anyone can read every record in classification_business_types",
        "description": "An access rule on classification_business_types lets anyone read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"cbt_read\" on table public.classification_business_types: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|classification_business_types",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "classification_business_types",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "classification_business_types",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|classification_business_types",
          "subject_kind": "table",
          "triage_context": "658c8b020850f866",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_83ec485f22582097",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in return_types",
        "description": "An access rule on return_types lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"return_types_read\" on table public.return_types: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|return_types",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "return_types",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "return_types",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|return_types",
          "subject_kind": "table",
          "triage_context": "199b91cf51d97515",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_8e440495fab84aa3",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in this table",
        "description": "An access rule on system_subscription_package lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Signed-in users read package\" on table public.system_subscription_package: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|system_subscription_package",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-10-28T04:49:52.156961205Z",
        "metadata": {
          "affected_action": "system_subscription_package",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "system_subscription_package",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|system_subscription_package",
          "subject_kind": "table",
          "triage_context": "288814930ff622d3",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_8e71fb6a86f4e02b",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in this table",
        "description": "An access rule on return_notification_templates lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"return_notification_templates_read\" on table public.return_notification_templates: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|return_notification_templates",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "return_notification_templates",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "return_notification_templates",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|return_notification_templates",
          "subject_kind": "table",
          "triage_context": "76e8b170417d8839",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_8f30cb5f217f5b9c",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in states",
        "description": "An access rule on states lets whoever signs up read every record in it, with no limit on which ones they can see. The technical details list 1 more.",
        "details": "Policy \"Auth read states\" on table public.states: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nPolicy \"Public read states\" on table public.states: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|states",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "states",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "states",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|states",
          "subject_kind": "table",
          "triage_context": "a45e90c376ede1b9",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_9d6c2043698ad4e7",
        "category": "exposed_data",
        "name": "Anyone can read every record in complaint_status_catalogue",
        "description": "An access rule on complaint_status_catalogue lets anyone read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Anyone can read status catalogue\" on table public.complaint_status_catalogue: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|complaint_status_catalogue",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "complaint_status_catalogue",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "complaint_status_catalogue",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|complaint_status_catalogue",
          "subject_kind": "table",
          "triage_context": "a53c544b9f4194d3",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_a3fd7bd60b2f5ff6",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in this table",
        "description": "An access rule on form_field_dependencies lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Anyone reads field dependencies\" on table public.form_field_dependencies: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|form_field_dependencies",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "form_field_dependencies",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "form_field_dependencies",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|form_field_dependencies",
          "subject_kind": "table",
          "triage_context": "3d8df5ee8e7ab0fc",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_a418ae3d51c82f06",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in late_fee_structures",
        "description": "An access rule on late_fee_structures lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Auth read late fees\" on table public.late_fee_structures: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|late_fee_structures",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "late_fee_structures",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "late_fee_structures",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|late_fee_structures",
          "subject_kind": "table",
          "triage_context": "61ce8b2102b0fd1f",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_a51f7c7a27551b3a",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in this table",
        "description": "An access rule on regulatory_request_types lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"request types readable\" on table public.regulatory_request_types: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|regulatory_request_types",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "regulatory_request_types",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "regulatory_request_types",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|regulatory_request_types",
          "subject_kind": "table",
          "triage_context": "0fcdb69b1a10890f",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_b7cb27daeb0da83e",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in document_types",
        "description": "An access rule on document_types lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"document_types_read\" on table public.document_types: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|document_types",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T13:04:57.796214715Z",
        "metadata": {
          "affected_action": "document_types",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "document_types",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|document_types",
          "subject_kind": "table",
          "triage_context": "e9f4542569cfada0",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_bad6f4331e82c67a",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in classification_aliases",
        "description": "An access rule on classification_aliases lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"classification_aliases_read\" on table public.classification_aliases: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|classification_aliases",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "classification_aliases",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "classification_aliases",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|classification_aliases",
          "subject_kind": "table",
          "triage_context": "c03e3ab182983d40",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_bfafb2d752049b08",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in complaint_types",
        "description": "An access rule on complaint_types lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Anyone reads complaint types\" on table public.complaint_types: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|complaint_types",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "complaint_types",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "complaint_types",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|complaint_types",
          "subject_kind": "table",
          "triage_context": "1913e09a5843095c",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_c13f9ad5c737611d",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in fee_types",
        "description": "An access rule on fee_types lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Authenticated read fee types\" on table public.fee_types: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|fee_types",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "fee_types",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "fee_types",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|fee_types",
          "subject_kind": "table",
          "triage_context": "d7263ca2ecba2251",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_c264c5c0a7df7d4c",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in fx_rates",
        "description": "An access rule on fx_rates lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"fx rates readable\" on table public.fx_rates: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|fx_rates",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "fx_rates",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "fx_rates",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|fx_rates",
          "subject_kind": "table",
          "triage_context": "b6231e912f161733",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_c43daddeb57b74a4",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in report_status_options",
        "description": "An access rule on report_status_options lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"report_status_options read\" on table public.report_status_options: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|report_status_options",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "report_status_options",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "report_status_options",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|report_status_options",
          "subject_kind": "table",
          "triage_context": "553828484b552735",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_c59f220b16762855",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in return_cutoff_config",
        "description": "An access rule on return_cutoff_config lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"return_cutoff_config_read\" on table public.return_cutoff_config: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|return_cutoff_config",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "return_cutoff_config",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "return_cutoff_config",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|return_cutoff_config",
          "subject_kind": "table",
          "triage_context": "71f04f6c20528907",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_c7b9a84d7ff5398d",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in monetary_configs",
        "description": "An access rule on monetary_configs lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"monetary config readable\" on table public.monetary_configs: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|monetary_configs",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "monetary_configs",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "monetary_configs",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|monetary_configs",
          "subject_kind": "table",
          "triage_context": "63d9ee3bfc5de60f",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_ce6d436171def524",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in master_data_types",
        "description": "An access rule on master_data_types lets whoever signs up read every record in it, with no limit on which ones they can see. The technical details list 1 more.",
        "details": "Policy \"Auth read master data types\" on table public.master_data_types: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nPolicy \"Public read master data types\" on table public.master_data_types: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|master_data_types",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "master_data_types",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "master_data_types",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|master_data_types",
          "subject_kind": "table",
          "triage_context": "3c80465e448d4923",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_ddc734f47af0000b",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in this table",
        "description": "An access rule on entity_membership_status_catalogue lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"entity_membership_status_catalogue_read\" on table public.entity_membership_status_catalogue: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|entity_membership_status_catalogue",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "entity_membership_status_catalogue",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "entity_membership_status_catalogue",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|entity_membership_status_catalogue",
          "subject_kind": "table",
          "triage_context": "a93c15a8729c4e23",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_e84214287abaff5e",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in services",
        "description": "An access rule on services lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"Authenticated read services\" on table public.services: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|services",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "services",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "services",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|services",
          "subject_kind": "table",
          "triage_context": "7048977fc3d447b7",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_f3b41ce78807a72f",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in ownership_types",
        "description": "An access rule on ownership_types lets whoever signs up read every record in it, with no limit on which ones they can see.",
        "details": "Policy \"ownership types readable\" on table public.ownership_types: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|ownership_types",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "ownership_types",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "ownership_types",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|ownership_types",
          "subject_kind": "table",
          "triage_context": "33ff5e4a3fd1ddac",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "RLS_EXPOSURE",
        "internal_id": "lov_db_rls_tautology_permissive_v1_f7074c8ebb5ac5b5",
        "category": "exposed_data",
        "name": "Whoever signs up can read every record in master_data_items",
        "description": "An access rule on master_data_items lets whoever signs up read every record in it, with no limit on which ones they can see. The technical details list 1 more.",
        "details": "Policy \"Auth read master data items\" on table public.master_data_items: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nPolicy \"Public read master data items\" on table public.master_data_items: its USING (true) clause lets every row through for SELECT. Replace it with a real predicate (e.g. auth.uid() = user_id), or keep it only if the data is meant to be public.\n\nLocation: public|master_data_items",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "master_data_items",
          "control_id": "LOV.DB.RLS_TAUTOLOGY_PERMISSIVE.V1",
          "control_threat": "These rules don't restrict which data people can see, change or add, so anyone they apply to can reach all of it.\n",
          "control_title": "Some access rules let everyone through",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "master_data_items",
                  "kind": "table"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "scanner_level": "warn",
          "subject": "public|master_data_items",
          "subject_kind": "table",
          "triage_context": "aa6afb870dc3df29",
          "triage_state": "carried",
          "triage_version": "luna-6-none/v2"
        }
      },
      {
        "id": "STORAGE_EXPOSURE",
        "internal_id": "lov_db_storage_objects_owner_unbound_v1_19810a700089752f",
        "category": "exposed_data",
        "name": "A rule lets anyone list files in branding-assets",
        "description": "Files in branding-assets are already public to anyone with a link, and this rule also lets anyone list the files it covers there.",
        "details": "Policy \"Anyone can read branding assets\" on storage.objects: its USING clause allows SELECT for client roles without tying rows to the caller (no auth.uid() binding), so every caller it covers can read every object it matches. Intended for public buckets (avatars, product images); for per-user files bind reads to their owner: owner_id = (select auth.uid()::text).\n\nLocation: storage|objects|Anyone can read branding assets",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "storage.objects / Anyone can read branding assets",
          "control_id": "LOV.DB.STORAGE_OBJECTS_OWNER_UNBOUND.V1",
          "control_threat": "These rules let the people they cover download, change, delete or add files without keeping each person to their own files.\n",
          "control_title": "Some file storage rules don't tie files to their owner",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "storage.objects / Anyone can read branding assets",
                  "kind": "policy"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "subject": "storage|objects|Anyone can read branding assets",
          "subject_kind": "policy"
        }
      },
      {
        "id": "STORAGE_EXPOSURE",
        "internal_id": "lov_db_storage_objects_owner_unbound_v1_64e81ee9a1233ed3",
        "category": "exposed_data",
        "name": "A file storage rule does not tie files to who uploaded them",
        "description": "This file storage rule does not tie the files it covers in secure-documents to whoever uploaded them, but other limits on it decide what the people it covers can actually reach.",
        "details": "Policy \"Authenticated registration uploads\" on storage.objects: its WITH CHECK clause allows INSERT for client roles without tying rows to the caller (no auth.uid() binding), so every caller it covers can modify every object it matches. Bind writes to their owner: owner_id = (select auth.uid()::text), or (storage.foldername(name))[1] = (select auth.uid()::text) for folder-per-user layouts.\n\nLocation: storage|objects|Authenticated registration uploads",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "storage.objects / Authenticated registration uploads",
          "control_id": "LOV.DB.STORAGE_OBJECTS_OWNER_UNBOUND.V1",
          "control_threat": "These rules let the people they cover download, change, delete or add files without keeping each person to their own files.\n",
          "control_title": "Some file storage rules don't tie files to their owner",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "storage.objects / Authenticated registration uploads",
                  "kind": "policy"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "subject": "storage|objects|Authenticated registration uploads",
          "subject_kind": "policy"
        }
      },
      {
        "id": "STORAGE_EXPOSURE",
        "internal_id": "lov_db_storage_objects_owner_unbound_v1_788428cbc75da7a9",
        "category": "exposed_data",
        "name": "A rule lets anyone list files in avatars",
        "description": "Files in avatars are already public to anyone with a link, and this rule also lets anyone list the files it covers there.",
        "details": "Policy \"Avatars are publicly readable\" on storage.objects: its USING clause allows SELECT for client roles without tying rows to the caller (no auth.uid() binding), so every caller it covers can read every object it matches. Intended for public buckets (avatars, product images); for per-user files bind reads to their owner: owner_id = (select auth.uid()::text).\n\nLocation: storage|objects|Avatars are publicly readable",
        "level": "info",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "storage.objects / Avatars are publicly readable",
          "control_id": "LOV.DB.STORAGE_OBJECTS_OWNER_UNBOUND.V1",
          "control_threat": "These rules let the people they cover download, change, delete or add files without keeping each person to their own files.\n",
          "control_title": "Some file storage rules don't tie files to their owner",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "storage.objects / Avatars are publicly readable",
                  "kind": "policy"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "subject": "storage|objects|Avatars are publicly readable",
          "subject_kind": "policy"
        }
      },
      {
        "id": "STORAGE_EXPOSURE",
        "internal_id": "lov_db_storage_objects_owner_unbound_v1_b75e4b0fd8c9af69",
        "category": "exposed_data",
        "name": "A rule lets anyone add files to secure-documents",
        "description": "On its own, this file storage rule lets anyone upload files into secure-documents without keeping each person's uploads apart from other people's files.",
        "details": "Policy \"Allow anon registration uploads\" on storage.objects: its WITH CHECK clause allows INSERT for client roles without tying rows to the caller (no auth.uid() binding), so every caller it covers can modify every object it matches. Bind writes to their owner: owner_id = (select auth.uid()::text), or (storage.foldername(name))[1] = (select auth.uid()::text) for folder-per-user layouts.\n\nLocation: storage|objects|Allow anon registration uploads",
        "level": "warn",
        "link": "https://docs.lovable.dev/features/security",
        "created_at": "2026-09-02T09:39:25.970381539Z",
        "metadata": {
          "affected_action": "storage.objects / Allow anon registration uploads",
          "control_id": "LOV.DB.STORAGE_OBJECTS_OWNER_UNBOUND.V1",
          "control_threat": "These rules let the people they cover download, change, delete or add files without keeping each person to their own files.\n",
          "control_title": "Some file storage rules don't tie files to their owner",
          "finding_family_kind": "control",
          "locations": [
            {
              "logicalLocations": [
                {
                  "fullyQualifiedName": "storage.objects / Allow anon registration uploads",
                  "kind": "policy"
                }
              ]
            }
          ],
          "projected_from_verdict": true,
          "subject": "storage|objects|Allow anon registration uploads",
          "subject_kind": "policy"
        }
      }
    ],
    "scanner_name": "lov_pgscan",
    "timestamp": "2026-12-04T08:16:54.62000463Z",
    "up_to_date": false,
    "version": "0.2.6"
  },
  "supply_chain": {
    "completion_status": "complete",
    "findings": [],
    "scanner_name": "supply_chain",
    "timestamp": "2026-12-03T10:15:42.438824483Z",
    "up_to_date": false,
    "version": "2.2.1"
  }
}