import { supabase } from '@/integrations/supabase/client';

export const APPLICATION_LOCKED_MESSAGE = 'This application has already been submitted or paid for and can no longer be edited or cancelled directly. Please contact the relevant department for assistance.';

export interface ApplicationActionState {
  can_edit: boolean;
  can_cancel: boolean;
  /** Payment completion/final submission are not answer editing. */
  can_complete: boolean;
  payment_locked?: boolean;
  correction?: boolean;
  message?: string;
}

export const RESTRICTED_APPLICATION_ACTIONS: ApplicationActionState = {
  can_edit: false, can_cancel: false, can_complete: false,
};

/** Caller-scoped server policy; missing/unreadable state never grants a mutation. */
export async function fetchApplicationActionStates(ids: string[]): Promise<Record<string, ApplicationActionState>> {
  if (!ids.length) return {};
  const { data, error } = await (supabase.rpc as any)('application_applicant_action_states', {
    _application_ids: [...new Set(ids)],
  });
  if (error) throw new Error(error.message);
  if (!data || typeof data !== 'object' || Array.isArray(data)) throw new Error('Application permissions could not be checked. Please refresh and try again.');
  return data;
}

export async function requireApplicationAction(id: string, action: 'can_edit' | 'can_cancel') {
  const states = await fetchApplicationActionStates([id]);
  if (states[id]?.[action] !== true) throw new Error(APPLICATION_LOCKED_MESSAGE);
}