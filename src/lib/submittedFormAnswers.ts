import { supabase } from '@/integrations/supabase/client';

/**
 * Answers shown read-only on Application Detail.
 *
 * The working copy on the application (`data.forms_data`) is shown as stored.
 * Where it holds nothing for a listed form, the server returns the applicant's
 * submitted record for the pinned form version (`application_submitted_form_answers`,
 * same read rule as the application). The browser never reads another person's
 * form responses directly and never invents answers.
 */
export type SubmittedAnswerSource = 'application' | 'submitted_response' | 'none';

export interface ServerFormAnswer {
  source: SubmittedAnswerSource;
  data: Record<string, unknown>;
  response_id?: string;
  version_id?: string | null;
  submitted_at?: string | null;
}

export type ServerFormAnswers = Record<string, ServerFormAnswer>;

const hasAnswers = (value: unknown): value is Record<string, unknown> =>
  !!value && typeof value === 'object' && !Array.isArray(value) && Object.keys(value as object).length > 0;

/** Listed forms whose working copy holds no answers. */
export function templatesMissingAnswers(
  templateIds: string[],
  formsData: Record<string, Record<string, unknown>> | null | undefined,
): string[] {
  return (templateIds || []).filter((tid) => !hasAnswers(formsData?.[tid]));
}

/**
 * Working copy wins whenever it has answers; the server's submitted record only
 * fills a form the working copy left empty. Forms not listed are never added.
 */
export function mergeSubmittedFormAnswers(
  templateIds: string[],
  formsData: Record<string, Record<string, unknown>> | null | undefined,
  serverAnswers: ServerFormAnswers | null | undefined,
): Record<string, Record<string, unknown>> {
  const merged: Record<string, Record<string, unknown>> = { ...(formsData || {}) };
  for (const tid of templateIds || []) {
    if (hasAnswers(merged[tid])) continue;
    const fromServer = serverAnswers?.[tid];
    if (fromServer && fromServer.source === 'submitted_response' && hasAnswers(fromServer.data)) {
      merged[tid] = fromServer.data;
    }
  }
  return merged;
}

export async function fetchSubmittedFormAnswers(applicationId: string): Promise<ServerFormAnswers> {
  const rpc = supabase.rpc as unknown as (
    fn: string,
    args: Record<string, unknown>,
  ) => Promise<{ data: unknown; error: { message: string } | null }>;
  const { data, error } = await rpc('application_submitted_form_answers', {
    _application_id: applicationId,
  });
  if (error) throw new Error(error.message);
  const forms = (data as { forms?: unknown } | null)?.forms;
  return forms && typeof forms === 'object' ? (forms as ServerFormAnswers) : {};
}
