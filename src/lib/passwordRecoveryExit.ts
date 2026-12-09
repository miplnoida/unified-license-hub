import { supabase } from '@/integrations/supabase/client';

/** Recovery sessions are not a completed sign-in. Discard them before leaving. */
export async function leavePasswordRecovery(destination: '/login' | '/forgot-password') {
  const { error } = await supabase.auth.signOut({ scope: 'local' });
  if (error) throw error;
  const { data, error: sessionError } = await supabase.auth.getSession();
  if (sessionError) throw sessionError;
  if (data.session) throw new Error('Password-reset session is still active');
  // A full navigation also discards any portal state hydrated before sign-out.
  window.location.replace(destination);
}