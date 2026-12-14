import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import type { Database } from '@/integrations/supabase/types';
import type { PolicyPageKey } from '@/lib/policyPages';

export type ContentPageVersion = Database['public']['Tables']['content_page_versions']['Row'];

export interface PublishedPolicyPage {
  page_key: string;
  title: string;
  content_html: string;
  version_number: number;
  published_at: string | null;
}

const versionsKey = (pageKey?: PolicyPageKey) => ['content-page-versions', pageKey ?? 'all'];
const publicKey = (pageKey: PolicyPageKey) => ['content-page-public', pageKey];

/** Every version the signed-in administrator may read, newest first. */
export function useContentPageVersions(pageKey?: PolicyPageKey) {
  return useQuery({
    queryKey: versionsKey(pageKey),
    queryFn: async (): Promise<ContentPageVersion[]> => {
      let q = supabase.from('content_page_versions').select('*').order('version_number', { ascending: false });
      if (pageKey) q = q.eq('page_key', pageKey);
      const { data, error } = await q;
      if (error) throw new Error(error.message);
      return data ?? [];
    },
  });
}

/** The currently published version, as any visitor sees it. Null when nothing is published. */
export function usePublishedPolicyPage(pageKey: PolicyPageKey) {
  return useQuery({
    queryKey: publicKey(pageKey),
    staleTime: 0,
    queryFn: async (): Promise<PublishedPolicyPage | null> => {
      const { data, error } = await supabase.rpc('content_page_public', { _page_key: pageKey });
      if (error) throw new Error(error.message);
      const row = Array.isArray(data) ? data[0] : data;
      return (row as PublishedPolicyPage | undefined) ?? null;
    },
  });
}

function useRefreshContent() {
  const qc = useQueryClient();
  return () => {
    void qc.invalidateQueries({ queryKey: ['content-page-versions'] });
    void qc.invalidateQueries({ queryKey: ['content-page-public'] });
  };
}

export function useSaveContentDraft(pageKey: PolicyPageKey) {
  const refresh = useRefreshContent();
  return useMutation({
    mutationFn: async (input: { title: string; contentHtml: string }): Promise<ContentPageVersion> => {
      const { data, error } = await supabase.rpc('content_page_save_draft', {
        _page_key: pageKey,
        _title: input.title,
        _content_html: input.contentHtml,
      });
      if (error) throw new Error(error.message);
      return data as ContentPageVersion;
    },
    onSuccess: refresh,
  });
}

export function usePublishContentVersion() {
  const refresh = useRefreshContent();
  return useMutation({
    mutationFn: async (versionId: string): Promise<ContentPageVersion> => {
      const { data, error } = await supabase.rpc('content_page_publish', { _version_id: versionId });
      if (error) throw new Error(error.message);
      return data as ContentPageVersion;
    },
    onSuccess: refresh,
  });
}
