import { describe, expect, it, vi, beforeEach } from 'vitest';
import { render, screen } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';

const rpc = vi.fn();
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: (...a: unknown[]) => rpc(...a) } }));
vi.mock('@/components/landing/LandingNav', () => ({ LandingNav: () => <nav /> }));
vi.mock('@/components/landing/LandingFooter', () => ({ LandingFooter: () => <footer /> }));

import PolicyPage from '@/pages/public/PolicyPage';

function show(pageKey: 'privacy_policy' | 'terms_conditions') {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  return render(
    <QueryClientProvider client={client}>
      <MemoryRouter><PolicyPage pageKey={pageKey} /></MemoryRouter>
    </QueryClientProvider>,
  );
}

describe('public legal pages', () => {
  beforeEach(() => rpc.mockReset());

  it('shows the published title and content without sign-in', async () => {
    rpc.mockResolvedValue({
      data: [{ page_key: 'privacy_policy', title: 'Privacy Notice', content_html: '<p>We keep your data safe.</p><script>x()</script>', version_number: 3, published_at: '2026-12-14T10:00:00Z' }],
      error: null,
    });
    show('privacy_policy');
    expect(await screen.findByRole('heading', { level: 1, name: 'Privacy Notice' })).toBeInTheDocument();
    expect(screen.getByText('We keep your data safe.')).toBeInTheDocument();
    expect(screen.getByTestId('policy-content').innerHTML).not.toContain('script');
    expect(rpc).toHaveBeenCalledWith('content_page_public', { _page_key: 'privacy_policy' });
  });

  it('says so when nothing has been published, instead of showing a draft', async () => {
    rpc.mockResolvedValue({ data: [], error: null });
    show('terms_conditions');
    expect(await screen.findByText('The Terms & Conditions has not been published yet.')).toBeInTheDocument();
  });

  it('reports a failed load rather than an empty page', async () => {
    rpc.mockResolvedValue({ data: null, error: { message: 'down' } });
    show('privacy_policy');
    expect(await screen.findByRole('alert')).toHaveTextContent('could not be loaded');
  });
});
