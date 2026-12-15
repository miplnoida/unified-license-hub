import { act, renderHook } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { accessCheckedFunctionFile, saveBlobAs } from '@/lib/accessCheckedFile';
import { useDownloadAcknowledgement } from '@/hooks/useSubmissionAcknowledgement';

vi.mock('@/lib/accessCheckedFile', () => ({ accessCheckedFunctionFile: vi.fn(), saveBlobAs: vi.fn() }));

function downloadHook() {
  const client = new QueryClient({ defaultOptions: { mutations: { retry: false } } });
  return renderHook(() => useDownloadAcknowledgement('application-1'), {
    wrapper: ({ children }) => <QueryClientProvider client={client}>{children}</QueryClientProvider>,
  });
}

describe('stored acknowledgement Download', () => {
  afterEach(() => { vi.restoreAllMocks(); vi.clearAllMocks(); });
  it('saves the authorized stored bytes directly without opening a tab', async () => {
    const blob = new Blob(['%PDF-1.4'], { type: 'application/pdf' });
    vi.mocked(accessCheckedFunctionFile).mockResolvedValue({ blob, url: 'blob:authorized', error: null });
    const open = vi.spyOn(window, 'open').mockImplementation(() => null);
    const { result } = downloadHook();
    await act(async () => { await result.current.mutateAsync(); });
    expect(accessCheckedFunctionFile).toHaveBeenCalledWith('application-acknowledgement', { action: 'download_url', application_id: 'application-1' }, 'acknowledgement.pdf');
    expect(saveBlobAs).toHaveBeenCalledWith(blob, 'acknowledgement.pdf');
    expect(open).not.toHaveBeenCalled();
  });
  it('preserves access refusals and never downloads an error response', async () => {
    vi.mocked(accessCheckedFunctionFile).mockResolvedValue({ blob: null, url: null, error: 'Access denied' });
    const { result } = downloadHook();
    await act(async () => { await expect(result.current.mutateAsync()).rejects.toThrow('Access denied'); });
    expect(saveBlobAs).not.toHaveBeenCalled();
  });
});