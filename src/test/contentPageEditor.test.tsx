import { describe, expect, it, vi, beforeEach } from 'vitest';
import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { MemoryRouter, Route, Routes } from 'react-router-dom';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';

const state: { rows: any[]; perms: Set<string> } = { rows: [], perms: new Set() };
const rpc = vi.fn();
vi.mock('@/integrations/supabase/client', () => ({
  supabase: {
    rpc: (...a: unknown[]) => rpc(...a),
    from: () => {
      const q: any = { select: () => q, order: () => q, eq: () => q, then: (ok: any) => Promise.resolve({ data: state.rows, error: null }).then(ok) };
      return q;
    },
  },
}));
vi.mock('@/hooks/usePermissions', () => ({
  useUserDynamicPermissions: () => ({ hasPermission: (_m: string, a: string) => state.perms.has(a), isLoading: false }),
}));
vi.mock('@/components/layout/DashboardLayout', () => ({ DashboardLayout: ({ children }: any) => <div>{children}</div> }));
vi.mock('@/components/shared/PageHeader', () => ({ PageHeader: ({ title, actions }: any) => <header><h1>{title}</h1>{actions}</header> }));
vi.mock('@/components/content/PolicyRichTextEditor', () => ({
  PolicyRichTextEditor: ({ value, onChange, disabled }: any) => (
    <textarea aria-label="Content" value={value} disabled={disabled} onChange={(e) => onChange(e.target.value)} />
  ),
}));
vi.mock('sweetalert2', () => ({ default: { fire: vi.fn().mockResolvedValue({ isConfirmed: true }) } }));
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }));

import ContentPageEditor from '@/pages/settings/ContentPageEditor';

const version = (over: Record<string, unknown>) => ({
  id: 'v1', page_key: 'privacy_policy', version_number: 1, title: 'Privacy Policy', content_html: '<p>Live text</p>',
  status: 'published', updated_at: '2026-12-14T09:00:00Z', updated_by_name: 'Content Officer',
  published_at: '2026-12-14T09:00:00Z', published_by_name: 'Content Officer', ...over,
});

function show() {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  return render(
    <QueryClientProvider client={client}>
      <MemoryRouter initialEntries={['/settings/content/privacy-policy']}>
        <Routes><Route path="/settings/content/:pageSlug" element={<ContentPageEditor />} /></Routes>
      </MemoryRouter>
    </QueryClientProvider>,
  );
}

describe('Content Management editor', () => {
  beforeEach(() => {
    rpc.mockReset();
    state.rows = [];
    state.perms = new Set(['view', 'create', 'edit', 'preview', 'publish', 'view_history']);
  });

  it('refuses to publish a draft with no content and shows the validation message', async () => {
    state.rows = [version({ id: 'd1', status: 'draft', content_html: '<p>&nbsp;</p>', published_at: null })];
    show();
    fireEvent.click(await screen.findByRole('button', { name: /^Publish$/ }));
    expect(await screen.findByRole('alert')).toHaveTextContent('Content cannot be empty. Add content before publishing.');
    expect(rpc).not.toHaveBeenCalled();
  });

  it('publishes a saved draft through the publish command', async () => {
    state.rows = [version({ id: 'd1', status: 'draft', published_at: null })];
    rpc.mockResolvedValue({ data: version({ id: 'd1' }), error: null });
    show();
    fireEvent.click(await screen.findByRole('button', { name: /^Publish$/ }));
    await waitFor(() => expect(rpc).toHaveBeenCalledWith('content_page_publish', { _version_id: 'd1' }));
  });

  it('keeps the published version on screen until Edit starts a new draft, and saves it as a draft', async () => {
    state.rows = [version({})];
    rpc.mockResolvedValue({ data: version({ id: 'd2', version_number: 2, status: 'draft' }), error: null });
    show();
    expect(await screen.findByText('Live text')).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /^Publish$/ })).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: /Edit \(creates a new draft\)/ }));
    fireEvent.change(screen.getByLabelText('Content'), { target: { value: '<p>Updated text</p>' } });
    expect(screen.getByRole('button', { name: /^Publish$/ })).toBeDisabled();
    fireEvent.click(screen.getByRole('button', { name: /Save as Draft/ }));
    await waitFor(() => expect(rpc).toHaveBeenCalledWith('content_page_save_draft', {
      _page_key: 'privacy_policy', _title: 'Privacy Policy', _content_html: '<p>Updated text</p>',
    }));
  });

  it('shows only the actions the role holds', async () => {
    state.perms = new Set(['view']);
    state.rows = [version({ id: 'd1', status: 'draft', published_at: null })];
    show();
    expect(await screen.findByLabelText('Content')).toBeDisabled();
    for (const name of [/Save as Draft/, /^Preview$/, /^Publish$/]) expect(screen.queryByRole('button', { name })).toBeNull();
    expect(screen.queryByText('Version history')).toBeNull();
  });

  it('requires a page title before saving', async () => {
    show();
    const title = await screen.findByLabelText(/Page Title/);
    fireEvent.change(title, { target: { value: '   ' } });
    fireEvent.click(screen.getByRole('button', { name: /Save as Draft/ }));
    expect(await screen.findByText('Page Title is required.')).toBeInTheDocument();
    expect(rpc).not.toHaveBeenCalled();
  });
});
