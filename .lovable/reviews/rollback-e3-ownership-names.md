# E3 Ownership/UBO name lookup
Change: one NAME_LOOKUPS entry in supabase/functions/_shared/report-generator.ts:
  { col: 'owned_party_id', out: 'owned_entity_name', table: 'parties', label: 'display_name' }
Runs only when the licensee lookup left the name empty; it uses the caller's client (RLS unchanged).
Rollback: git restore --source=dff03f939 supabase/functions/_shared/report-generator.ts, then redeploy generate-report and run-scheduled-reports.
