import { beforeEach, describe, expect, it, vi } from 'vitest';
import { fireEvent, render, screen, within } from '@testing-library/react';
import { MemoryRouter, Route, Routes } from 'react-router-dom';

let canViewUsers = true;
let canViewRegistration = true;
let allowedSections: Record<string, boolean> = {};

vi.mock('@/hooks/usePermissions', () => ({
  useUserDynamicPermissions: () => ({
    isLoading: false,
    hasPermission: (module: string, action: string) => {
      if (module === 'user_management' && action === 'view') return canViewUsers;
      if (module === 'registration_management' && action === 'view') return canViewRegistration;
      return true;
    },
  }),
}));
vi.mock('@/hooks/useSubscriptionPackage', () => ({
  useSubscriptionPackage: () => ({ isModuleEnabled: () => true }),
}));
vi.mock('@/hooks/useEntity360', () => ({
  useEntity360Overview: () => ({
    isLoading: false,
    error: null,
    data: { found: true, entity: { id: 'ent-1', name: 'Harbour Credit Union' }, sections: allowedSections },
  }),
}));
vi.mock('@/components/entity-detail/WebUsersTab', () => ({
  default: ({ entityId, entityName }: { entityId: string; entityName?: string }) => (
    <p>Web users of {entityName} ({entityId})</p>
  ),
}));
vi.mock('@/components/entity-detail/PpocTab', () => ({
  default: ({ entityId, entityName }: { entityId: string; entityName?: string }) => (
    <p>Registration PPOC of {entityName} ({entityId})</p>
  ),
}));
const { stub } = vi.hoisted(() => ({ stub: (_name: string) => () => null }));
vi.mock('@/components/entity-detail/Entity360Header', () => ({ Entity360Header: stub('header') }));
vi.mock('@/components/entity-detail/Entity360Overview', () => ({ Entity360OverviewPanel: stub('overview') }));
vi.mock('@/components/entity-detail/EntitySupervisoryStatePanel', () => ({ EntitySupervisoryStatePanel: stub('state') }));
vi.mock('@/components/prudential/EntityPrudentialStatePanel', () => ({ EntityPrudentialStatePanel: stub('prudential') }));
vi.mock('@/components/fit-and-proper/EntityFitAndProperPanel', () => ({ EntityFitAndProperPanel: stub('fp') }));
vi.mock('@/components/entity/OnboardingActivityPanel', () => ({ OnboardingActivityPanel: stub('onboarding') }));
vi.mock('@/components/help/ScreenHelpLink', () => ({ ScreenHelpLink: stub('help') }));
vi.mock('@/components/entity-detail/Entity360SectionView', () => ({ Entity360SectionView: stub('section') }));
vi.mock('@/components/entity-detail/Entity360TimelinePanel', () => ({ Entity360TimelinePanel: stub('timeline') }));
vi.mock('@/components/entity-detail/EntityAmlPanel', () => ({ EntityAmlPanel: stub('aml') }));
vi.mock('@/components/entity-detail/EntityReportingCurrencyPanel', () => ({ EntityReportingCurrencyPanel: stub('currency') }));
vi.mock('@/components/entity-detail/OwnershipTreePanel', () => ({ OwnershipTreePanel: stub('tree') }));
vi.mock('@/components/entity-detail/SupervisoryTimelinePanel', () => ({ SupervisoryTimelinePanel: stub('sup-timeline') }));
vi.mock('@/components/entity-detail/EntitySupervisory360Panel', () => ({ EntitySupervisory360Panel: stub('sup360') }));
vi.mock('@/components/addresses/SubjectAddressPanel', () => ({ SubjectAddressPanel: stub('addresses') }));

import Entity360Detail from '@/pages/entities/Entity360Detail';

function open(path = '/entities/ent-1') {
  return render(
    <MemoryRouter initialEntries={[path]}>
      <Routes><Route path="/entities/:entityId" element={<Entity360Detail />} /></Routes>
    </MemoryRouter>,
  );
}
const nav = () => screen.getByRole('navigation', { name: 'Entity profile sections' });

describe('Entity 360 Web Users section', () => {
  beforeEach(() => { canViewUsers = true; canViewRegistration = true; allowedSections = {}; });

  it('lists Web Users and shows the panel for this institution when selected', async () => {
    open();
    fireEvent.click(within(nav()).getByRole('button', { name: 'Web Users' }));
    expect(await screen.findByText('Web users of Harbour Credit Union (ent-1)')).toBeInTheDocument();
    expect(within(nav()).getByRole('button', { name: 'Web Users' })).toHaveAttribute('aria-current', 'true');
  });

  it('opens Web Users directly from a link', async () => {
    open('/entities/ent-1?section=web_users');
    expect(await screen.findByText('Web users of Harbour Credit Union (ent-1)')).toBeInTheDocument();
  });

  it('hides the entry and the panel without the user-management view permission', () => {
    canViewUsers = false;
    open('/entities/ent-1?section=web_users');
    expect(within(nav()).queryByRole('button', { name: 'Web Users' })).not.toBeInTheDocument();
    expect(screen.queryByText(/Web users of/)).not.toBeInTheDocument();
  });

  it('still lists Web Users when no identity section is readable', () => {
    allowedSections = { identity: false, licences: false, business_profile: false };
    open();
    expect(within(nav()).getByRole('button', { name: 'Web Users' })).toBeInTheDocument();
  });

  it('lists PPOC separately and shows the registration panel when selected', async () => {
    open();
    fireEvent.click(within(nav()).getByRole('button', { name: 'PPOC' }));
    expect(await screen.findByText('Registration PPOC of Harbour Credit Union (ent-1)')).toBeInTheDocument();
    expect(screen.queryByText(/Web users of/)).not.toBeInTheDocument();
    expect(within(nav()).getByRole('button', { name: 'PPOC' })).toHaveAttribute('aria-current', 'true');
  });

  it('opens PPOC directly from a link', async () => {
    open('/entities/ent-1?section=ppoc');
    expect(await screen.findByText('Registration PPOC of Harbour Credit Union (ent-1)')).toBeInTheDocument();
  });

  it('hides PPOC without registration view access while retaining Web Users access', () => {
    canViewRegistration = false;
    open('/entities/ent-1?section=ppoc');
    expect(within(nav()).queryByRole('button', { name: 'PPOC' })).not.toBeInTheDocument();
    expect(screen.queryByText(/Registration PPOC of/)).not.toBeInTheDocument();
    expect(within(nav()).getByRole('button', { name: 'Web Users' })).toBeInTheDocument();
  });

  it('keeps the historic-date control outside the scrolling list', () => {
    open();
    const scroller = screen.getByTestId('e360-nav-scroll');
    expect(within(scroller).getByRole('button', { name: 'Overview' })).toBeInTheDocument();
    expect(within(scroller).queryByRole('button', { name: 'View as at a date' })).not.toBeInTheDocument();
    expect(within(nav()).getByRole('button', { name: 'View as at a date' })).toBeInTheDocument();
  });
});
