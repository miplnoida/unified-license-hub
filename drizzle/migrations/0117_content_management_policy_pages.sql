-- 1. Permission catalogue ------------------------------------------------------
INSERT INTO public.sec_modules(key, label, description, module_type, audience, sort_order, is_system, is_active)
SELECT 'content_management', 'Content Management',
       'Privacy Policy and Terms & Conditions shown on the public portal',
       m.module_type, m.audience, 905, true, true
  FROM public.sec_modules m WHERE m.key = 'settings'
ON CONFLICT (key) DO NOTHING;

INSERT INTO public.sec_permissions(module_id, key, label, description, sort_order, is_sensitive, is_enforced, is_system, is_active)
SELECT m.id, a.key, a.label, a.descr, a.ord, a.sens, true, true, true
  FROM public.sec_modules m
  CROSS JOIN (VALUES
    ('view','View content','Open Content Management and read drafts and published pages',10,false),
    ('create','Create content','Create the first version of a page',20,false),
    ('edit','Edit content','Edit a draft, or start a new draft from the published version',30,false),
    ('preview','Preview content','Preview a draft as it will appear on the public portal',40,false),
    ('publish','Publish content','Publish a draft to the public portal',50,true),
    ('view_history','View version history','See earlier versions and the publication history',60,false)
  ) AS a(key,label,descr,ord,sens)
 WHERE m.key = 'content_management'
ON CONFLICT (module_id, key) DO NOTHING;

INSERT INTO public.permission_modules(key, label, description, audience, sort_order, is_system, is_active)
VALUES ('content_management','Content Management','Privacy Policy and Terms & Conditions shown on the public portal','internal',905,true,true)
ON CONFLICT (key) DO NOTHING;

INSERT INTO public.permission_actions(module_id, key, label, description, sort_order, is_system, audience, is_active)
SELECT m.id, a.key, a.label, a.descr, a.ord, true, 'internal', true
  FROM public.permission_modules m
  CROSS JOIN (VALUES
    ('view','View content','Open Content Management and read drafts and published pages',10),
    ('create','Create content','Create the first version of a page',20),
    ('edit','Edit content','Edit a draft, or start a new draft from the published version',30),
    ('preview','Preview content','Preview a draft as it will appear on the public portal',40),
    ('publish','Publish content','Publish a draft to the public portal',50),
    ('view_history','View version history','See earlier versions and the publication history',60)
  ) AS a(key,label,descr,ord)
 WHERE m.key = 'content_management'
ON CONFLICT (module_id, key) DO NOTHING;

INSERT INTO public.permissions(name, module, description, action_id, enforced, deprecated)
SELECT a.key, 'content_management', a.description, a.id, true, false
  FROM public.permission_actions a
  JOIN public.permission_modules m ON m.id = a.module_id
 WHERE m.key = 'content_management'
   AND NOT EXISTS (
     SELECT 1 FROM public.permissions p WHERE p.module = 'content_management' AND p.name = a.key
   );

INSERT INTO public.sec_routes(key, path_pattern, match_type, required_permission_id, audience, is_protected, is_system, is_active, priority)
SELECT 'route_settings_content', '/settings/content', 'prefix', p.id, 'internal', true, true, true, 100
  FROM public.sec_permissions p
  JOIN public.sec_modules m ON m.id = p.module_id
 WHERE m.key = 'content_management' AND p.key = 'view'
ON CONFLICT (key) DO NOTHING;

INSERT INTO public.sec_navigation_items(key, parent_id, label, description, item_type, route_id, href_override, icon_key, sort_order, audience, is_active, show_in_sidebar, show_in_search, keywords, is_system, admin_only, required_permission_id)
SELECT 'nav_adm_sys_content', c.parent_id, 'Content Management',
       'Privacy Policy and Terms & Conditions shown on the public portal',
       'link', r.id, '/settings/content', 'BookOpenCheck', 45, 'internal', true, false, true,
       ARRAY['privacy policy','terms','terms and conditions','content','legal'], true, false, r.required_permission_id
  FROM public.sec_navigation_items c
  JOIN public.sec_routes r ON r.key = 'route_settings_content'
 WHERE c.key = 'nav_adm_sys_currency'
ON CONFLICT (key) DO NOTHING;

-- 2. Versioned content --------------------------------------------------------
CREATE TABLE public.content_page_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  page_key text NOT NULL CHECK (page_key IN ('privacy_policy','terms_conditions')),
  version_number integer NOT NULL CHECK (version_number > 0),
  title text NOT NULL,
  content_html text NOT NULL DEFAULT '',
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','published','archived')),
  created_by uuid,
  created_by_name text,
  updated_by uuid,
  updated_by_name text,
  published_by uuid,
  published_by_name text,
  published_at timestamptz,
  archived_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (page_key, version_number)
);
CREATE UNIQUE INDEX content_page_versions_one_published ON public.content_page_versions (page_key) WHERE status = 'published';
CREATE UNIQUE INDEX content_page_versions_one_draft ON public.content_page_versions (page_key) WHERE status = 'draft';

GRANT SELECT ON public.content_page_versions TO authenticated;
GRANT ALL ON public.content_page_versions TO service_role;
ALTER TABLE public.content_page_versions ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Content managers read page versions" ON public.content_page_versions
  FOR SELECT TO authenticated
  USING (
    (select public.has_permission((select auth.uid()), 'content_management', 'view'))
    AND (
      status <> 'archived'
      OR (select public.has_permission((select auth.uid()), 'content_management', 'view_history'))
    )
  );

-- 3. Commands -----------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.content_plain_text(_html text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path TO 'public'
AS $$
  SELECT btrim(regexp_replace(
           replace(replace(regexp_replace(coalesce(_html,''), '<[^>]*>', ' ', 'g'), '&nbsp;', ' '), chr(160), ' '),
           '\s+', ' ', 'g'));
$$;

CREATE OR REPLACE FUNCTION public.content_page_save_draft(_page_key text, _title text, _content_html text)
RETURNS public.content_page_versions
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_name text;
  v_title text := btrim(coalesce(_title,''));
  v_row public.content_page_versions;
  v_has_any boolean;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Sign in to manage content.' USING ERRCODE = '42501';
  END IF;
  IF _page_key NOT IN ('privacy_policy','terms_conditions') THEN
    RAISE EXCEPTION 'Unknown page.' USING ERRCODE = '22023';
  END IF;
  IF v_title = '' THEN
    RAISE EXCEPTION 'Page Title is required.' USING ERRCODE = '22023';
  END IF;
  IF length(v_title) > 200 THEN
    RAISE EXCEPTION 'Page Title must be 200 characters or fewer.' USING ERRCODE = '22023';
  END IF;
  IF length(coalesce(_content_html,'')) > 500000 THEN
    RAISE EXCEPTION 'Content is too long.' USING ERRCODE = '22023';
  END IF;

  PERFORM pg_advisory_xact_lock(hashtext('content_page:' || _page_key));
  SELECT coalesce(nullif(btrim(full_name),''), 'Administrator') INTO v_name FROM public.profiles WHERE id = v_uid;
  v_name := coalesce(v_name, 'Administrator');

  SELECT * INTO v_row FROM public.content_page_versions
   WHERE page_key = _page_key AND status = 'draft' FOR UPDATE;

  IF FOUND THEN
    IF NOT public.has_permission(v_uid, 'content_management', 'edit') THEN
      RAISE EXCEPTION 'You do not have permission to edit content.' USING ERRCODE = '42501';
    END IF;
    UPDATE public.content_page_versions
       SET title = v_title, content_html = coalesce(_content_html,''),
           updated_by = v_uid, updated_by_name = v_name, updated_at = now()
     WHERE id = v_row.id
     RETURNING * INTO v_row;
    RETURN v_row;
  END IF;

  SELECT EXISTS (SELECT 1 FROM public.content_page_versions WHERE page_key = _page_key) INTO v_has_any;
  IF v_has_any THEN
    IF NOT public.has_permission(v_uid, 'content_management', 'edit') THEN
      RAISE EXCEPTION 'You do not have permission to edit content.' USING ERRCODE = '42501';
    END IF;
  ELSIF NOT public.has_permission(v_uid, 'content_management', 'create') THEN
    RAISE EXCEPTION 'You do not have permission to create content.' USING ERRCODE = '42501';
  END IF;

  INSERT INTO public.content_page_versions
    (page_key, version_number, title, content_html, status, created_by, created_by_name, updated_by, updated_by_name)
  VALUES
    (_page_key,
     (SELECT coalesce(max(version_number), 0) + 1 FROM public.content_page_versions WHERE page_key = _page_key),
     v_title, coalesce(_content_html,''), 'draft', v_uid, v_name, v_uid, v_name)
  RETURNING * INTO v_row;
  RETURN v_row;
END;
$$;

CREATE OR REPLACE FUNCTION public.content_page_publish(_version_id uuid)
RETURNS public.content_page_versions
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_name text;
  v_row public.content_page_versions;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Sign in to manage content.' USING ERRCODE = '42501';
  END IF;
  IF NOT public.has_permission(v_uid, 'content_management', 'publish') THEN
    RAISE EXCEPTION 'You do not have permission to publish content.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_row FROM public.content_page_versions WHERE id = _version_id FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'This version no longer exists.' USING ERRCODE = 'P0002';
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext('content_page:' || v_row.page_key));
  IF v_row.status <> 'draft' THEN
    RAISE EXCEPTION 'Only a draft can be published.' USING ERRCODE = '22023';
  END IF;
  IF btrim(v_row.title) = '' THEN
    RAISE EXCEPTION 'Page Title is required.' USING ERRCODE = '22023';
  END IF;
  IF public.content_plain_text(v_row.content_html) = '' THEN
    RAISE EXCEPTION 'Content cannot be empty. Add content before publishing.' USING ERRCODE = '22023';
  END IF;

  SELECT coalesce(nullif(btrim(full_name),''), 'Administrator') INTO v_name FROM public.profiles WHERE id = v_uid;
  v_name := coalesce(v_name, 'Administrator');

  UPDATE public.content_page_versions
     SET status = 'archived', archived_at = now()
   WHERE page_key = v_row.page_key AND status = 'published';

  UPDATE public.content_page_versions
     SET status = 'published', published_at = now(), published_by = v_uid, published_by_name = v_name
   WHERE id = v_row.id
   RETURNING * INTO v_row;
  RETURN v_row;
END;
$$;

CREATE OR REPLACE FUNCTION public.content_page_public(_page_key text)
RETURNS TABLE (page_key text, title text, content_html text, version_number integer, published_at timestamptz)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $$
  SELECT v.page_key, v.title, v.content_html, v.version_number, v.published_at
    FROM public.content_page_versions v
   WHERE v.page_key = _page_key AND v.status = 'published';
$$;

REVOKE EXECUTE ON FUNCTION public.content_page_save_draft(text, text, text) FROM PUBLIC, anon;
REVOKE EXECUTE ON FUNCTION public.content_page_publish(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.content_page_save_draft(text, text, text) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.content_page_publish(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.content_page_public(text) TO anon, authenticated, service_role;

INSERT INTO public.sec_anon_execute_allowlist(function_name, classification, justification)
VALUES ('content_page_public', 'PUBLIC_RPC_REQUIRED',
        'Public Privacy Policy and Terms & Conditions pages read the currently published version without an account; drafts and history are never returned.')
ON CONFLICT (function_name) DO NOTHING;