CREATE OR REPLACE FUNCTION public.form_schema_contains_field(_schema jsonb)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
SET search_path TO 'public'
AS $function$
  WITH roots AS (
    SELECT _schema AS sections
    WHERE jsonb_typeof(_schema) = 'array'
    UNION ALL
    SELECT _schema->'sections'
    WHERE jsonb_typeof(_schema) = 'object'
      AND jsonb_typeof(_schema->'sections') = 'array'
  ),
  section_items AS (
    SELECT s.value AS section
    FROM roots r
    CROSS JOIN LATERAL jsonb_array_elements(r.sections) s
  ),
  direct_fields AS (
    SELECT f.value AS field
    FROM section_items si
    CROSS JOIN LATERAL jsonb_array_elements(
      CASE WHEN jsonb_typeof(si.section->'fields') = 'array'
        THEN si.section->'fields' ELSE '[]'::jsonb END
    ) f
  ),
  row_items AS (
    SELECT r.value AS row
    FROM section_items si
    CROSS JOIN LATERAL jsonb_array_elements(
      CASE WHEN jsonb_typeof(si.section->'rows') = 'array'
        THEN si.section->'rows' ELSE '[]'::jsonb END
    ) r
  ),
  row_fields AS (
    SELECT f.value AS field
    FROM row_items ri
    CROSS JOIN LATERAL jsonb_array_elements(
      CASE WHEN jsonb_typeof(ri.row->'fields') = 'array'
        THEN ri.row->'fields' ELSE '[]'::jsonb END
    ) f
  )
  SELECT EXISTS (SELECT 1 FROM direct_fields WHERE jsonb_typeof(field) = 'object')
      OR EXISTS (SELECT 1 FROM row_fields WHERE jsonb_typeof(field) = 'object')
      OR EXISTS (
        SELECT 1 FROM section_items
        WHERE jsonb_typeof(section) = 'object'
          AND (section ? 'field_name' OR section ? 'field_key')
      );
$function$;