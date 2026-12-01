-- Undo DEF-E3-54: restore examination_create as defined in sql-e3-a1-a5-approved-fixes.sql (section A2), then remove the QA team entry.
-- (Run section "A2 DEF-E3-30" of sql-e3-a1-a5-approved-fixes.sql.)
DELETE FROM public.examination_team_members WHERE id = 'e3d54000-0000-4000-8000-000000000001';
