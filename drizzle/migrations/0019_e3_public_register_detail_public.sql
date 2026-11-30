-- E3: signed-out public entity detail via a narrow read-only wrapper.
-- The existing public_entity_register_detail is unchanged and stays non-anon.
-- The wrapper returns only an allow-listed set of keys, and licence conditions are removed.
CREATE OR REPLACE FUNCTION public.public_entity_register_detail_public(_slug text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $fn$
DECLARE v jsonb;
BEGIN
  IF _slug IS NULL OR length(_slug) > 200 THEN RETURN jsonb_build_object('found', false); END IF;
  v := public.public_entity_register_detail(_slug);
  IF COALESCE((v->>'found')::boolean, false) IS NOT TRUE THEN RETURN jsonb_build_object('found', false); END IF;
  RETURN jsonb_build_object(
    'found', true,
    'slug', v->'slug',
    'legal_name', v->'legal_name',
    'trading_name', v->'trading_name',
    'sector', v->'sector',
    'entity_status', v->'entity_status',
    'publication_policy', v->'publication_policy',
    'publication_policy_label', v->'publication_policy_label',
    'former_names', COALESCE(v->'former_names', '[]'::jsonb),
    'enforcement', COALESCE(v->'enforcement', '[]'::jsonb),
    'licences', COALESCE((SELECT jsonb_agg(jsonb_build_object(
        'license_number', x->'license_number', 'license_type', x->'license_type', 'status', x->'status',
        'valid_from', x->'valid_from', 'valid_until', x->'valid_until', 'is_primary', x->'is_primary'))
      FROM jsonb_array_elements(COALESCE(v->'licences','[]'::jsonb)) x), '[]'::jsonb)
  );
END $fn$;
REVOKE ALL ON FUNCTION public.public_entity_register_detail_public(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.public_entity_register_detail_public(text) TO anon, authenticated, service_role;
