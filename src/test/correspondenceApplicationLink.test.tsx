import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { render, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { MemoryRouter } from 'react-router-dom';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { IntakeForm, type IntakeCaseContext } from '@/components/correspondence/IntakeForm';

const rpc = vi.fn();
let applicationRow: Record<string, unknown> | null;

const elementPrototype = Element.prototype as any;
elementPrototype.hasPointerCapture ??= () => false;
elementPrototype.setPointerCapture ??= () => {};
elementPrototype.releasePointerCapture ??= () => {};
elementPrototype.scrollIntoView ??= () => {};

vi.mock('@/integrations/supabase/client', () => ({
  supabase: {
    from: (table: string) => {
      if (table !== 'applications') throw new Error(`Unexpected table: ${table}`);
      return {
        select: () => ({
          eq: (_column: string, value: string) => ({
            maybeSingle: async () => ({
              data: applicationRow && ['APP-2026-002049', 'application-1'].includes(value) ? applicationRow : null,
              error: null,
            }),
          }),
        }),
      };
    },
    rpc: (...args: unknown[]) => rpc(...args),
  },
}));

function renderForm(onCreated = vi.fn(), caseContext?: IntakeCaseContext) {
  const queryClient = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  render(
    <QueryClientProvider client={queryClient}>
      <MemoryRouter>
        <IntakeForm onCreated={onCreated} caseContext={caseContext} />
      </MemoryRouter>
    </QueryClientProvider>,
  );
  return onCreated;
}

async function chooseApplication(user: ReturnType<typeof userEvent.setup>) {
  await user.click(screen.getByRole('button', { name: 'Capture correspondence' }));
  await user.click(screen.getByLabelText('Linked case type'));
  await user.click(await screen.findByRole('option', { name: 'Application' }));
}

async function fillRequiredFields(user: ReturnType<typeof userEvent.setup>) {
  await user.type(screen.getByPlaceholderText('Full name'), 'Licensing Desk');
  await user.type(screen.getByPlaceholderText('Brief subject line'), 'Payment review');
}

describe('application correspondence capture', () => {
  beforeEach(() => {
    rpc.mockReset();
    applicationRow = {
      id: 'application-1',
      application_number: 'APP-2026-002049',
      entity_id: 'entity-1',
      institution: { name: 'Rodney Bay Community Credit Union Ltd' },
    };
    rpc.mockImplementation(async (name: string) => {
      if (name === 'search_licensees') {
        return {
          data: [
            { id: 'entity-other', name: 'Apex Commercial Bank' },
            { id: 'entity-1', name: 'Rodney Bay Community Credit Union Ltd' },
          ],
          error: null,
        };
      }
      if (name === 'create_correspondence_thread') return { data: 'thread-1', error: null };
      throw new Error(`Unexpected RPC: ${name}`);
    });
  });

  it('links the real application and overrides a previously chosen institution', async () => {
    const user = userEvent.setup();
    const onCreated = renderForm();
    await user.click(screen.getByRole('button', { name: 'Capture correspondence' }));

    const institutionSearch = await screen.findByPlaceholderText('Search entity…');
    const institutionField = institutionSearch.parentElement as HTMLElement;
    await user.click(within(institutionField).getByRole('combobox'));
    await user.click(await screen.findByRole('option', { name: 'Apex Commercial Bank' }));

    await user.click(screen.getByLabelText('Linked case type'));
    await user.click(await screen.findByRole('option', { name: 'Application' }));
    await user.type(screen.getByLabelText('Case reference'), 'app-2026-002049');

    expect(await screen.findByText('Rodney Bay Community Credit Union Ltd')).toBeInTheDocument();
    expect(screen.getByText('The application determines the institution.')).toBeInTheDocument();
    expect(screen.queryByPlaceholderText('Search entity…')).not.toBeInTheDocument();

    await fillRequiredFields(user);
    await user.click(screen.getByRole('button', { name: 'Capture & auto-route' }));

    await waitFor(() => expect(onCreated).toHaveBeenCalledWith('thread-1'));
    const createCall = rpc.mock.calls.find(([name]) => name === 'create_correspondence_thread');
    expect(createCall?.[1]).toMatchObject({
      _source_type: 'application',
      _source_id: 'application-1',
      _source_reference: 'APP-2026-002049',
      _licensee_id: 'entity-1',
    });
  });

  it('uses the application institution when capture starts inside the case', async () => {
    const user = userEvent.setup();
    const onCreated = renderForm(vi.fn(), {
      sourceType: 'application',
      sourceId: 'application-1',
      sourceReference: 'APP-2026-002049',
      licenseeId: 'entity-other',
    });
    await user.click(screen.getByRole('button', { name: 'Capture correspondence' }));

    expect(await screen.findByText('Rodney Bay Community Credit Union Ltd')).toBeInTheDocument();
    expect(screen.getByLabelText('Linked case type')).toBeDisabled();
    expect(screen.getByLabelText('Case reference')).toHaveAttribute('readonly');
    expect(screen.queryByPlaceholderText('Search entity…')).not.toBeInTheDocument();

    await fillRequiredFields(user);
    await user.click(screen.getByRole('button', { name: 'Capture & auto-route' }));

    await waitFor(() => expect(onCreated).toHaveBeenCalledWith('thread-1'));
    const createCall = rpc.mock.calls.find(([name]) => name === 'create_correspondence_thread');
    expect(createCall?.[1]).toMatchObject({
      _source_id: 'application-1',
      _source_reference: 'APP-2026-002049',
      _licensee_id: 'entity-1',
    });
  });

  it('refuses to create correspondence for an unknown application number', async () => {
    const user = userEvent.setup();
    const onCreated = renderForm();
    await chooseApplication(user);
    await user.type(screen.getByLabelText('Case reference'), 'APP-2026-999999');

    expect(await screen.findByText('No accessible application matches this number.')).toBeInTheDocument();
    await fillRequiredFields(user);
    await user.click(screen.getByRole('button', { name: 'Capture & auto-route' }));

    expect(rpc).not.toHaveBeenCalledWith('create_correspondence_thread', expect.anything());
    expect(onCreated).not.toHaveBeenCalled();
  });

  it('accepts no case reference while the case type is Not linked', async () => {
    const user = userEvent.setup();
    renderForm();
    await user.click(screen.getByRole('button', { name: 'Capture correspondence' }));
    const reference = screen.getByLabelText('Case reference');
    expect(reference).toBeDisabled();

    await user.click(screen.getByLabelText('Linked case type'));
    await user.click(await screen.findByRole('option', { name: 'Application' }));
    await user.type(screen.getByLabelText('Case reference'), 'APP-2026-002049');
    await user.click(screen.getByLabelText('Linked case type'));
    await user.click(await screen.findByRole('option', { name: 'Not linked' }));
    expect(screen.getByLabelText('Case reference')).toHaveValue('');
    expect(screen.getByLabelText('Case reference')).toBeDisabled();
  });
});
