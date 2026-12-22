-- Undo of 0245: institutions go back to the issued-final-only reader (the screen must call it again).
DROP FUNCTION IF EXISTS public.entity_examination_released_reports();
COMMENT ON FUNCTION public.entity_examination_reports() IS NULL;
