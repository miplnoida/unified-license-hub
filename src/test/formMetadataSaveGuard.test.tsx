import { renderHook, act } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { describe, expect, it, vi } from 'vitest';
import { useSaveFormTemplate } from '@/hooks/useFormTemplates';
import { supabase } from '@/integrations/supabase/client';

vi.mock('@/integrations/supabase/client', () => ({ supabase: { from: vi.fn(), rpc: vi.fn() } }));

describe('browser save metadata guard', () => {
  it.each(['sector_id', 'sub_sector_id', 'category_id'] as const)('rejects a missing %s before any server call', async key => {
    vi.clearAllMocks();
    const client = new QueryClient({ defaultOptions: { mutations: { retry: false } } });
    const { result } = renderHook(() => useSaveFormTemplate(), {
      wrapper: ({ children }) => <QueryClientProvider client={client}>{children}</QueryClientProvider>,
    });
    await act(async () => {
      await expect(result.current.mutateAsync({
        template: { id: 'form-1', form_type: 'pre_license', name: 'Licence application', sector_id: 'sector-1', sub_sector_id: 'sub-1', category_id: 'category-1', [key]: null } as any,
        sections: [],
      })).rejects.toThrow('Please select');
    });
    expect(supabase.from).not.toHaveBeenCalled();
    expect(supabase.rpc).not.toHaveBeenCalled();
  });
});