import { beforeEach, describe, expect, it, vi } from 'vitest';
import { render, screen } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { MemoryRouter } from 'react-router-dom';
import { WorkflowPanel } from '@/components/applications/WorkflowPanel';

const fixture = vi.hoisted(() => ({ internal: false, loading: false }));
vi.mock('@/contexts/AuthContext', () => ({ useAuth: () => ({ user: { id: 'viewer', role: 'applicant' } }) }));
vi.mock('@/hooks/usePermissions', () => ({ useUserDynamicPermissions: () => ({
  isInternal: fixture.internal, isLoading: fixture.loading,
  hasModuleAccess: () => true, enforceDynamic: true,
}) }));
vi.mock('@tanstack/react-query', async importOriginal => ({
  ...await importOriginal<typeof import('@tanstack/react-query')>(),
  useQuery: () => ({ data: undefined }),
}));
vi.mock('@/hooks/useWorkflowEngine', () => ({
  useWorkflow: () => ({ data: undefined }),
  useWorkflowSteps: () => ({ data: [] }),
  useWorkflowInstances: () => ({ data: [], isLoading: false, error: null, refetchInstances: vi.fn() }),
}));
vi.mock('@/hooks/useStepActions', () => ({ useStepActions: () => ({ data: [] }) }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: {} }));

function open(entityType: 'application' | 'registration') {
  render(<MemoryRouter><QueryClientProvider client={new QueryClient()}>
    <WorkflowPanel applicationId="record" workflowId="workflow" workflowEnabled applicationStatus="draft" entityType={entityType} />
  </QueryClientProvider></MemoryRouter>);
}

beforeEach(() => Object.assign(fixture, { internal: false, loading: false }));
describe('shared workflow audience', () => {
  it.each(['application', 'registration'] as const)('refuses external %s viewers even with module access', entity => {
    open(entity);
    expect(screen.getByText(`You do not have permission to review this ${entity}.`)).toBeVisible();
    expect(screen.queryByText(`No active workflow instance found for this ${entity}.`)).not.toBeInTheDocument();
  });
  it.each(['application', 'registration'] as const)('accepts canonical internal %s viewers despite an applicant legacy projection', entity => {
    fixture.internal = true;
    open(entity);
    expect(screen.getByText(`No active workflow instance found for this ${entity}.`)).toBeVisible();
    expect(screen.queryByText(`You do not have permission to review this ${entity}.`)).not.toBeInTheDocument();
  });
  it('shows loading rather than refusing unresolved staff access', () => {
    fixture.loading = true;
    open('application');
    expect(screen.getByRole('status')).toHaveTextContent('Loading review access…');
    expect(screen.queryByText('You do not have permission to review this application.')).not.toBeInTheDocument();
  });
});