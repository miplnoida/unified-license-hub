import { fireEvent, render, screen } from '@testing-library/react';
import { MemoryRouter, Route, Routes } from 'react-router-dom';
import { beforeEach, describe, expect, it, vi } from 'vitest';

const access = vi.hoisted(() => ({ allowed: true }));
vi.mock('@/hooks/usePermissions', () => ({
  useUserDynamicPermissions: () => ({
    hasPermission: (module: string, action: string) => access.allowed && module === 'content_management' && action === 'view',
  }),
}));
vi.mock('@/components/layout/DashboardLayout', () => ({ DashboardLayout: ({ children }: any) => <main>{children}</main> }));
import SettingsHub from '@/pages/settings/SettingsHub';

function show() {
  render(<MemoryRouter initialEntries={['/settings']}><Routes>
    <Route path="/settings" element={<SettingsHub />} />
    <Route path="/settings/content" element={<h1>Manage legal pages</h1>} />
  </Routes></MemoryRouter>);
}

describe('Content Management in the existing Settings hub', () => {
  beforeEach(() => { access.allowed = true; });

  it('opens the legal-page manager from the Settings card', () => {
    show();
    const link = screen.getByRole('link', { name: 'Content Management' });
    expect(link).toHaveAttribute('href', '/settings/content');
    fireEvent.click(link);
    expect(screen.getByRole('heading', { name: 'Manage legal pages' })).toBeInTheDocument();
  });

  it('does not offer the card without content-management view permission', () => {
    access.allowed = false;
    show();
    expect(screen.queryByRole('link', { name: 'Content Management' })).not.toBeInTheDocument();
    expect(screen.getByText('Branding', { exact: true })).toBeInTheDocument();
  });
});