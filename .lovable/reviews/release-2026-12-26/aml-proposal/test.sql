-- Runs only on a private rehearsal database holding made-up institutions. Everything is rolled back.
\set ON_ERROR_STOP 1
BEGIN;
SET LOCAL session_replication_role = replica;
SELECT id AS u FROM rehearsal_fixture_ids WHERE kind = 'user' ORDER BY id LIMIT 1 \gset
SELECT id AS v FROM rehearsal_fixture_ids WHERE kind = 'user' ORDER BY id LIMIT 1 OFFSET 1 \gset
SELECT id AS fsra FROM regulators WHERE code = 'FSRA' \gset
SELECT gen_random_uuid() AS other, gen_random_uuid() AS other_sector \gset
INSERT INTO regulators (id, name, code, status) VALUES (:'other', 'Harbour Prudential Authority', 'HPA', 'active');
INSERT INTO sectors (id, name, regulator_id) VALUES (:'other_sector', 'Harbour Banking', :'other');
UPDATE profiles SET user_type = 'employee', status = 'active', role = 'analyst', regulator_id = :'fsra', licensee_id = NULL WHERE id IN (:'u', :'v');
DELETE FROM sec_user_roles WHERE user_id IN (:'u', :'v');
INSERT INTO sec_user_roles (user_id, role_id) SELECT :'u', id FROM sec_roles WHERE name = 'AML/CFT Supervision Supervisor';
INSERT INTO staff_portfolios (user_id, regulator_id, regulatory_function_id, status, effective_from)
  SELECT :'u', :'fsra', id, 'active', now() - interval '1 day' FROM regulatory_functions WHERE module_key = 'aml_supervision';
-- The second person holds a general supervisory view and no AML/CFT responsibility at all.
INSERT INTO sec_user_roles (user_id, role_id) SELECT :'v', r.id FROM sec_roles r WHERE r.name = 'Conduct Supervisor';
DELETE FROM licensees WHERE id NOT IN (SELECT id FROM licensees ORDER BY id LIMIT 40);
UPDATE licensees SET sector_id = (SELECT id FROM sectors WHERE regulator_id = :'fsra' ORDER BY name LIMIT 1);
UPDATE licensees SET sector_id = :'other_sector', lead_regulator_id = NULL, license_id = NULL WHERE id IN (SELECT id FROM licensees ORDER BY id LIMIT 15);
DELETE FROM entity_licenses;
SET LOCAL session_replication_role = origin;
SELECT set_config('request.jwt.claims', json_build_object('sub', :'u', 'role', 'authenticated')::text, true) IS NOT NULL;
SELECT :'phase' || ' | AML/CFT supervisor of one regulator | view=' || has_any_permission(:'u', ARRAY['aml_supervision.view','supervisory_spine.view'])
  || ' | shown=' || jsonb_array_length(supervisory_portfolio_internal('{}')->'entities')
  || ' | of another regulator=' || (SELECT count(*) FROM jsonb_array_elements(supervisory_portfolio_internal('{}')->'entities') r JOIN licensees l ON l.id = (r->>'entity_id')::uuid WHERE l.sector_id = :'other_sector');
SELECT set_config('request.jwt.claims', json_build_object('sub', :'v', 'role', 'authenticated')::text, true) IS NOT NULL;
SELECT :'phase' || ' | conduct supervisor without AML/CFT responsibility | view=' || has_any_permission(:'v', ARRAY['aml_supervision.view','supervisory_spine.view'])
  || ' | shown=' || jsonb_array_length(supervisory_portfolio_internal('{}')->'entities')
  || ' | of another regulator=' || (SELECT count(*) FROM jsonb_array_elements(supervisory_portfolio_internal('{}')->'entities') r JOIN licensees l ON l.id = (r->>'entity_id')::uuid WHERE l.sector_id = :'other_sector');
SELECT :'phase' || ' | outcome totals still answer=' || (supervisory_outcome_portfolio_totals_internal('{}') IS NOT NULL);
ROLLBACK;
