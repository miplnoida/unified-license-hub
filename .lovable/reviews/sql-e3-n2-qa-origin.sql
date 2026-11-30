-- E3-N2 PROPOSAL (NOT APPLIED). Durable QA origin for notifications.
CREATE TABLE public.qa_identity_registry (
  user_id uuid PRIMARY KEY,
  matched_email text NOT NULL,
  recorded_at timestamptz NOT NULL DEFAULT now()
);
GRANT ALL ON public.qa_identity_registry TO service_role;
ALTER TABLE public.qa_identity_registry ENABLE ROW LEVEL SECURITY;
-- no authenticated/anon policies: service-role (edge functions) and definer functions only.

CREATE OR REPLACE FUNCTION public.qa_identity_email_match(_e text) RETURNS boolean
LANGUAGE sql IMMUTABLE SET search_path = public AS $$
  SELECT _e ~* '^qa-e[0-9]+[-a-z0-9]*@' OR _e ~* '^agent-test\+[a-z0-9]+@example\.com$' OR _e ~* '@qa\.olras\.invalid$'
$$;

CREATE OR REPLACE FUNCTION public.trg_qa_identity_register() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.email IS NOT NULL AND public.qa_identity_email_match(NEW.email) THEN
    INSERT INTO public.qa_identity_registry(user_id, matched_email) VALUES (NEW.id, NEW.email)
    ON CONFLICT (user_id) DO NOTHING;
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_profiles_qa_identity_register AFTER INSERT OR UPDATE OF email ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.trg_qa_identity_register();

INSERT INTO public.qa_identity_registry(user_id, matched_email)
  SELECT id, email FROM public.profiles WHERE public.qa_identity_email_match(email)
  ON CONFLICT DO NOTHING;
INSERT INTO public.qa_identity_registry(user_id, matched_email)
  VALUES ('979f8281-7022-42a1-ac2f-ec447e903a4e', 'agent-test+2b48bfcb@example.com') ON CONFLICT DO NOTHING;

-- notification_enqueue_event: before insert, set payload = payload || '{"qa_origin":true}'
-- when _entity_id or payload->>'target_user_id' or auth.uid() is in qa_identity_registry.
-- (exact function body to be produced from the live definition at apply time; not altered here)

-- Edge (supabase/functions/_shared/qa-suppression.ts, isQaOriginated): first line
--   if ((payload as any)?.qa_origin === true) return true;
-- plus a registry lookup on the collected ids before the profile lookup.
