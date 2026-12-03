DROP POLICY corr_messages_read ON public.correspondence_messages;
CREATE POLICY corr_messages_read ON public.correspondence_messages
  FOR SELECT TO authenticated
  USING (
    correspondence_thread_visible(thread_id, auth.uid())
    AND ((is_internal_note = false) OR is_internal_staff(auth.uid()))
    AND ((is_draft = false) OR (author_id = auth.uid()) OR is_internal_staff(auth.uid()))
  );
