import { afterEach, describe, expect, it, vi } from 'vitest';
import { cleanup, render, screen } from '@testing-library/react';
import { MemoryRouter, Route, Routes } from 'react-router-dom';
const h = vi.hoisted(() => ({ internal: false, loading: false, error: false, data: {} as Record<string, unknown> }));
vi.mock('@/hooks/useEffectivePortalContext', () => ({ useEffectivePortalContext: () => ({ loading: false, isInternal: h.internal }) }));
vi.mock('@/hooks/useApplicationActionStates', () => ({ useApplicationActionStates: () => ({ isLoading: h.loading, isError: h.error, data: h.data }) }));
import { ApplicationEditGate } from '@/components/auth/ApplicationEditGate';
import { APPLICATION_LOCKED_MESSAGE } from '@/lib/applicationActionPolicy';

afterEach(() => { cleanup(); h.internal = false; h.loading = false; h.error = false; h.data = {}; });
function open(path = '/applications/a/forms', pattern = '/applications/:applicationId/forms') {
  render(<MemoryRouter initialEntries={[path]}><Routes><Route path={pattern} element={<ApplicationEditGate><input aria-label="Application answer" /></ApplicationEditGate>} /></Routes></MemoryRouter>);
}
describe('application edit URLs', () => {
  it('allows unpaid draft editing', () => {
    h.data = { a: { can_edit: true, can_cancel: true } }; open();
    expect(screen.getByLabelText('Application answer')).toBeVisible();
  });
  it.each([
    ['/applications/a/forms', '/applications/:applicationId/forms'],
    ['/applications/a/continue', '/applications/:id/continue'],
    ['/post-licensee/applications/a/forms', '/post-licensee/applications/:applicationId/forms'],
    ['/applications/new?draft=a', '/applications/new'],
    ['/pre-license/new?draft=a', '/pre-license/new'],
  ])('blocks a submitted edit URL %s', (path, pattern) => {
    h.data = { a: { can_edit: false, can_cancel: false, can_complete: false } }; open(path, pattern);
    expect(screen.queryByLabelText('Application answer')).not.toBeInTheDocument();
    expect(screen.getByRole('alert')).toHaveTextContent(APPLICATION_LOCKED_MESSAGE);
    expect(screen.getByRole('link', { name: 'View application' })).toHaveAttribute('href', '/applications/a?view=readonly');
  });
  it('keeps payment and final submission separate from paid-answer editing', () => {
    h.data = { a: { can_edit: false, can_cancel: false, can_complete: true } }; open();
    expect(screen.queryByLabelText('Application answer')).not.toBeInTheDocument();
    expect(screen.getByRole('link', { name: 'Complete payment / Submit' })).toHaveAttribute('href', '/applications/a?mode=complete&tab=fees');
  });
  it('allows officer-returned correction', () => {
    h.data = { a: { can_edit: true, can_cancel: false, correction: true } }; open();
    expect(screen.getByLabelText('Application answer')).toBeVisible();
  });
  it('does not render answers while permissions are loading', () => {
    h.loading = true; open(); expect(screen.queryByLabelText('Application answer')).not.toBeInTheDocument();
  });
  it('preserves staff permissions', () => {
    h.internal = true; open(); expect(screen.getByLabelText('Application answer')).toBeVisible();
  });
  it('allows starting a genuinely new application', () => {
    open('/applications/new', '/applications/new'); expect(screen.getByLabelText('Application answer')).toBeVisible();
  });
  it('fails closed when the policy cannot be read', () => {
    h.error = true; open(); expect(screen.queryByLabelText('Application answer')).not.toBeInTheDocument();
    expect(screen.getByRole('alert')).toHaveTextContent('Application permissions could not be checked');
  });
});