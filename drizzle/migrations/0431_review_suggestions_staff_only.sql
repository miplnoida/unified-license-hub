-- Review suggestions follow the same read rule as internal review comments: only the staff
-- who hold the review permission for the record's current workflow step.

-- The suggestions table reused the general "can this person see this record" test, which also
-- answers yes for the person who filed the record. It now uses the same dedicated test the
-- review comments were given.

SET search_path = '';

DROP POLICY IF EXISTS review_suggestions_select ON public.review_suggestions;

CREATE POLICY review_suggestions_select ON public.review_suggestions
  FOR SELECT TO authenticated
  USING (public.can_read_review_comments((SELECT auth.uid()), entity_type, entity_id));
