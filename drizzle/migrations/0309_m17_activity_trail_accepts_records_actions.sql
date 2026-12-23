-- Module 17: the document activity trail accepts the new records-management entries.
ALTER TABLE public.document_action_logs DROP CONSTRAINT document_action_logs_action_check;
ALTER TABLE public.document_action_logs ADD CONSTRAINT document_action_logs_action_check CHECK (action = ANY (ARRAY[
  'upload','new_version','replace','delete','restore','download','make_current','version_created',
  'document_registered','version_added','metadata_updated','classified','context_applied','record_linked',
  'archived','restored','soft_deleted','verification_verified','verification_rejected','verification_pending',
  'acceptance_accepted','acceptance_conditionally_accepted','acceptance_rejected','acceptance_pending',
  'downloaded','hold_placed','hold_released','disposal_proposed','disposal_rejected','disposed','disposal_reversed',
  'file_check_requested']));
