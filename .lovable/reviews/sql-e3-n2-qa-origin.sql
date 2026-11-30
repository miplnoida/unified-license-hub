-- E3-N2: durable QA origin for notifications (applied via migration e3_n2_qa_origin)
CREATE TABLE IF NOT EXISTS public.qa_identity_registry (
  user_id uuid PRIMARY KEY,
  matched_email text NOT NULL,
  source text NOT NULL DEFAULT 'profile',
  recorded_at timestamptz NOT NULL DEFAULT now()
);
REVOKE ALL ON public.qa_identity_registry FROM anon, authenticated;
GRANT ALL ON public.qa_identity_registry TO service_role;
ALTER TABLE public.qa_identity_registry ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.qa_identity_email_match(_e text) RETURNS boolean
LANGUAGE sql IMMUTABLE SET search_path = public AS $$
  SELECT coalesce(_e ~* '^qa-e[0-9]+[-a-z0-9]*@' OR _e ~* '^agent-test\+[a-z0-9]+@example\.com$' OR _e ~* '@qa\.olras\.invalid$', false)
$$;

CREATE OR REPLACE FUNCTION public.trg_qa_identity_register() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF public.qa_identity_email_match(NEW.email) THEN
    INSERT INTO public.qa_identity_registry(user_id, matched_email) VALUES (NEW.id, NEW.email)
    ON CONFLICT (user_id) DO NOTHING;
  END IF;
  RETURN NEW;
END $$;
REVOKE EXECUTE ON FUNCTION public.trg_qa_identity_register() FROM public, anon, authenticated;
DROP TRIGGER IF EXISTS trg_profiles_qa_identity_register ON public.profiles;
CREATE TRIGGER trg_profiles_qa_identity_register AFTER INSERT OR UPDATE OF email ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.trg_qa_identity_register();

INSERT INTO public.qa_identity_registry(user_id, matched_email)
  SELECT id, email FROM public.profiles WHERE public.qa_identity_email_match(email)
  ON CONFLICT DO NOTHING;
INSERT INTO public.qa_identity_registry(user_id, matched_email, source)
  VALUES ('979f8281-7022-42a1-ac2f-ec447e903a4e', 'agent-test+2b48bfcb@example.com', 'incident_e3_n2')
  ON CONFLICT DO NOTHING;

ALTER TABLE public.notification_event_queue ADD COLUMN IF NOT EXISTS qa_origin boolean NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION public.trg_notification_queue_qa_origin() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_ids uuid[] := ARRAY[]::uuid[];
  v_qa boolean := false;
  v_qa_regulator constant uuid := '7ddec9a7-2a4d-40ef-a87d-5c1ba7ec3ece';
BEGIN
  -- On UPDATE keep the value fixed at creation (delayed dispatch cannot change it).
  IF TG_OP = 'UPDATE' THEN NEW.qa_origin := OLD.qa_origin; RETURN NEW; END IF;
  -- Caller-supplied values are ignored; recomputed server-side.
  IF NEW.entity_id IS NOT NULL THEN v_ids := v_ids || NEW.entity_id; END IF;
  IF auth.uid() IS NOT NULL THEN v_ids := v_ids || auth.uid(); END IF;
  SELECT v_ids || coalesce(array_agg(v::uuid), ARRAY[]::uuid[]) INTO v_ids
    FROM jsonb_each_text(CASE WHEN jsonb_typeof(NEW.payload)='object' THEN NEW.payload ELSE '{}'::jsonb END) AS e(k, v)
   WHERE v ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$';
  v_qa := v_qa_regulator = ANY(v_ids)
       OR EXISTS (SELECT 1 FROM public.qa_identity_registry r WHERE r.user_id = ANY(v_ids))
       OR EXISTS (SELECT 1 FROM public.applications a WHERE a.id = ANY(v_ids)
                   AND (a.regulator_id = v_qa_regulator OR a.applicant_id IN (SELECT user_id FROM public.qa_identity_registry)))
       OR EXISTS (SELECT 1 FROM public.complaints c WHERE c.id = ANY(v_ids)
                   AND (c.regulator_id = v_qa_regulator OR public.qa_identity_email_match(c.email)
                        OR c.internal_created_by IN (SELECT user_id FROM public.qa_identity_registry)));
  NEW.qa_origin := coalesce(v_qa, false);
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  NEW.qa_origin := false; RETURN NEW;
END $$;
REVOKE EXECUTE ON FUNCTION public.trg_notification_queue_qa_origin() FROM public, anon, authenticated;
DROP TRIGGER IF EXISTS trg_notification_queue_qa_origin ON public.notification_event_queue;
CREATE TRIGGER trg_notification_queue_qa_origin BEFORE INSERT OR UPDATE ON public.notification_event_queue
  FOR EACH ROW EXECUTE FUNCTION public.trg_notification_queue_qa_origin();
