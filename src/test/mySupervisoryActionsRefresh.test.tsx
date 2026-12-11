import { describe, expect, it, vi } from 'vitest';
import React from 'react';
import { renderHook, waitFor } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';

vi.mock('@/integrations/supabase/client', () => ({
  supabase: { rpc: vi.fn().mockResolvedValue({ data: { ok: true, response_id: 'r1' }, error: null }) },
}));
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }));

import { useSubmitActionResponse } from '@/hooks/usePrudentialActionLifecycle';

describe('institution response to a supervisory action', () => {
  it('reloads "My supervisory actions" after the response is submitted', async () => {
    const qc = new QueryClient();
    const invalidate = vi.spyOn(qc, 'invalidateQueries');
    const wrapper = ({ children }: { children: React.ReactNode }) => (
      <QueryClientProvider client={qc}>{children}</QueryClientProvider>
    );
    const { result } = renderHook(() => useSubmitActionResponse(), { wrapper });
    await result.current.mutateAsync({ action_id: 'a1', narrative: 'Remediation completed', document_ids: [] });
    await waitFor(() =>
      expect(invalidate).toHaveBeenCalledWith({ queryKey: ['my_supervisory_actions'] }),
    );
  });
});
