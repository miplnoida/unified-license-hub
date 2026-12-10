import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { MemoryRouter } from 'react-router-dom';

const rpc = vi.fn();
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: (...a: unknown[]) => rpc(...a) } }));
vi.mock('@/components/auth/GuardedButton', () => ({
  GuardedButton: ({ children, module: _m, action: _a, ...rest }: any) => <button {...rest}>{children}</button>,
}));
vi.mock('@/components/governance/ReasonDialog', () => ({ ReasonDialog: () => null }));

import { EntityReportingCurrencyPanel } from '@/components/entity-detail/EntityReportingCurrencyPanel';
import { currencyUnresolvedNotice, fxDatePolicyLabel } from '@/hooks/useEntityCurrency';

const lists = { can_manage: true, current_user_id: 'u1', regulator_bodies: [], multi_regulator: false,
  approval_mode: null, pending_proposals: [], history: [], data_remediation_required: false, mandated_definitions: [] };

function show(overview: unknown) {
  rpc.mockImplementation(async (fn: string) =>
    fn === 'entity_currency_profile_overview' ? { data: overview, error: null } : { data: [], error: null });
  render(
    <QueryClientProvider client={new QueryClient({ defaultOptions: { queries: { retry: false } } })}>
      <MemoryRouter><EntityReportingCurrencyPanel entityId="e1" /></MemoryRouter>
    </QueryClientProvider>,
  );
}

describe('Entity 360 Reporting & currency tab', () => {
  beforeEach(() => rpc.mockReset());

  it('shows a complete answer', async () => {
    show({ ...lists, ok: true, entity_id: 'e1', regulator_id: 'r1', currency: 'XCD', source: 'REGULATOR_BASE',
      as_of: '2026-12-09', entity_currency_profile_id: null, monetary_config_id: 'm1',
      regulator_base_currency: 'XCD', regulator_reporting_currency: 'XCD', returns_fx_date_policy: 'PERIOD_END',
      approval_mode: 'DIRECT_AUTHORIZED' });
    expect(await screen.findByText('period end')).toBeInTheDocument();
    expect(screen.queryByText('Reporting currency not determined')).toBeNull();
  });

  it('explains a missing regulator instead of failing', async () => {
    show({ ...lists, ok: false, error: 'ENTITY_REGULATOR_UNRESOLVED' });
    expect(await screen.findByText(/No regulator is assigned to this institution/)).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: 'Set override' })).toBeNull();
  });

  it('explains a regulator without currency setup', async () => {
    show({ ...lists, ok: false, error: 'REGULATOR_MONETARY_CONFIG_MISSING:0b0e' });
    expect(await screen.findByText(/regulator has no currency setup yet/)).toBeInTheDocument();
  });

  it('displays when the lists are missing too', async () => {
    show({ ok: false, error: 'SOMETHING_ELSE' });
    expect(await screen.findByText('Reporting currency could not be determined for this institution.')).toBeInTheDocument();
  });
});

describe('currency helpers', () => {
  it('returns no notice for a resolved currency', () => {
    expect(currencyUnresolvedNotice({ ok: true, currency: 'XCD' })).toBeNull();
  });
  it('labels a missing FX date policy', () => {
    expect(fxDatePolicyLabel(undefined)).toBe('Not configured');
    expect(fxDatePolicyLabel('FILING_DATE')).toBe('filing date');
  });
});
