import { describe, expect, it, vi, beforeEach } from 'vitest';
import { render, screen, waitFor, fireEvent } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';

const rpc = vi.fn();
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: (...a: unknown[]) => rpc(...a) } }));

import PrimaryUserRequiredNotice from '@/components/entity-detail/PrimaryUserRequiredNotice';
import {
  APPLICANT_PORTAL_USERS_NOTE,
  PRIMARY_USER_REQUIRED_TEXT,
  generatedLicenceWarning,
  parsePrimaryUserStatus,
  webUsersTabPath,
} from '@/lib/institutionPrimaryUser';
import { licenseeTabFromParam } from '@/lib/licenseeDetailTab';
import {
  primaryUserNoticeDecision,
  primaryUserNoticePayload,
  PRIMARY_USER_REQUIRED_ENTITY_TYPE,
} from '../../supabase/functions/approve-pre-licensee/primaryUserNotice';
import {
  regulatorSourceFor,
  resolveHolderRows,
  ruleModuleAction,
} from '../../supabase/functions/dispatch-notification-event/regulatorPermissionHolders';

const ENTITY = 'aa220000-0000-4000-8000-000000000006';

function renderNotice(action?: React.ReactNode) {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  return render(
    <QueryClientProvider client={client}>
      <MemoryRouter>
        <PrimaryUserRequiredNotice entityId={ENTITY} action={action} />
      </MemoryRouter>
    </QueryClientProvider>,
  );
}

describe('Primary User required notice (staff)', () => {
  beforeEach(() => rpc.mockReset());

  it('shows the notice and the offered action when the server says there is none', async () => {
    rpc.mockResolvedValue({ data: { has_primary: false, primary_count: 0 }, error: null });
    renderNotice(<button>Create Primary User</button>);
    expect(await screen.findByText(PRIMARY_USER_REQUIRED_TEXT)).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Create Primary User' })).toBeInTheDocument();
    expect(rpc).toHaveBeenCalledWith('entity_primary_user_status', { _entity_id: ENTITY });
  });

  it('shows nothing when a Primary User exists', async () => {
    rpc.mockResolvedValue({ data: { has_primary: true, primary_count: 1 }, error: null });
    renderNotice(<button>Create Primary User</button>);
    await waitFor(() => expect(rpc).toHaveBeenCalled());
    await waitFor(() => expect(screen.queryByTestId('primary-user-required-notice')).not.toBeInTheDocument());
    expect(screen.queryByTestId('primary-user-status-error')).not.toBeInTheDocument();
    expect(screen.queryByRole('button', { name: 'Create Primary User' })).not.toBeInTheDocument();
  });

  it('shows an error with Retry on a failed read, never the "no Primary User" wording or the action', async () => {
    rpc.mockResolvedValue({ data: null, error: { message: 'ENTITY_NOT_AVAILABLE' } });
    renderNotice(<button>Create Primary User</button>);
    expect(await screen.findByTestId('primary-user-status-error')).toBeInTheDocument();
    expect(screen.queryByText(PRIMARY_USER_REQUIRED_TEXT)).not.toBeInTheDocument();
    expect(screen.queryByRole('button', { name: 'Create Primary User' })).not.toBeInTheDocument();

    rpc.mockResolvedValue({ data: { has_primary: false }, error: null });
    fireEvent.click(screen.getByRole('button', { name: /Retry/ }));
    expect(await screen.findByText(PRIMARY_USER_REQUIRED_TEXT)).toBeInTheDocument();
  });

  it('treats a malformed answer as a failed read', () => {
    expect(() => parsePrimaryUserStatus(null)).toThrow();
    expect(() => parsePrimaryUserStatus({})).toThrow();
    expect(parsePrimaryUserStatus({ has_primary: false })).toBe('missing');
    expect(parsePrimaryUserStatus({ has_primary: true })).toBe('present');
  });
});

describe('institution page tab link', () => {
  it('opens the named tab, and keeps the default for an unknown or missing value', () => {
    expect(licenseeTabFromParam('web-users')).toBe('web-users');
    expect(licenseeTabFromParam('ppoc')).toBe('ppoc');
    expect(licenseeTabFromParam('licenses')).toBe('licenses');
    expect(licenseeTabFromParam('not-a-tab')).toBe('background');
    expect(licenseeTabFromParam(null)).toBe('background');
    expect(webUsersTabPath(ENTITY)).toBe(`/admin/licensees/${ENTITY}?tab=web-users`);
  });
});

describe('applicant note', () => {
  it('uses the approved wording, which stays true in every state', () => {
    expect(APPLICANT_PORTAL_USERS_NOTE).toBe(
      "Your institution's portal users are managed by the regulator. Post-licence services are used through those accounts, not this one.",
    );
  });
});

describe('licence issue: whether staff must be told', () => {
  it('is required only on an explicit "no Primary User"', () => {
    expect(primaryUserNoticeDecision({ has_primary: false }, null).kind).toBe('required');
    expect(primaryUserNoticeDecision({ has_primary: true }, null).kind).toBe('not_required');
  });

  it('a failed or malformed read is unknown, never "no Primary User"', () => {
    expect(primaryUserNoticeDecision(null, { message: 'down' }).kind).toBe('status_unknown');
    expect(primaryUserNoticeDecision({ has_primary: false }, { message: 'down' }).kind).toBe('status_unknown');
    expect(primaryUserNoticeDecision(null, null).kind).toBe('status_unknown');
    expect(primaryUserNoticeDecision({}, null).kind).toBe('status_unknown');
  });

  it('the notice names only the institution, the licence and the Web Users link', () => {
    const payload = primaryUserNoticePayload({
      licenseeId: ENTITY, licenseeName: 'Rodney Bay Payments Ltd', licenseId: 'lic-1',
      licenseNumber: 'LIC-2026-0001', baseUrl: 'https://olras.mishainfotech.com/',
    });
    expect(payload).toEqual({
      entity_name: 'Rodney Bay Payments Ltd',
      license_number: 'LIC-2026-0001',
      license_id: 'lic-1',
      licensee_id: ENTITY,
      route: `/admin/licensees/${ENTITY}?tab=web-users`,
      cta_label: 'Open Web Users',
      cta_url: `https://olras.mishainfotech.com/admin/licensees/${ENTITY}?tab=web-users`,
    });
    for (const key of Object.keys(payload)) expect(key).not.toMatch(/email|password|setup|applicant|user_id/);
    expect(PRIMARY_USER_REQUIRED_ENTITY_TYPE).toBe('licensee_web_users');
  });

  it('adds no link when the portal address is missing or not secure', () => {
    const base = { licenseeId: ENTITY, licenseeName: 'X', licenseId: 'l', licenseNumber: 'n' };
    expect(primaryUserNoticePayload({ ...base }).cta_url).toBeUndefined();
    expect(primaryUserNoticePayload({ ...base, baseUrl: 'http://insecure.example' }).cta_url).toBeUndefined();
  });
});

describe('recipient rule regulator_permission_holders', () => {
  it('uses permission holders only, ignoring administrators when a holder exists', () => {
    expect(resolveHolderRows([
      { user_id: 'officer-1', basis: 'permission_holder' },
      { user_id: 'officer-1', basis: 'permission_holder' },
      { user_id: 'admin-1', basis: 'regulator_admin_fallback' },
    ])).toEqual({ recipients: ['officer-1'], fallbackUsed: false });
  });

  it('falls back to the regulator administrators and reports the fallback', () => {
    expect(resolveHolderRows([{ user_id: 'admin-1', basis: 'regulator_admin_fallback' }]))
      .toEqual({ recipients: ['admin-1'], fallbackUsed: true });
  });

  it('reports the fallback even when nobody at all could be resolved', () => {
    expect(resolveHolderRows([])).toEqual({ recipients: [], fallbackUsed: true });
    expect(resolveHolderRows(null)).toEqual({ recipients: [], fallbackUsed: true });
  });

  it('ignores rows of an unknown basis and blank ids', () => {
    expect(resolveHolderRows([
      { user_id: 'x', basis: 'request_supplied' }, { user_id: ' ', basis: 'permission_holder' },
    ])).toEqual({ recipients: [], fallbackUsed: true });
  });

  it('reads the regulator from a stored licence or institution only', () => {
    expect(regulatorSourceFor('license')).toBe('license');
    expect(regulatorSourceFor('licensee_web_users')).toBe('licensee');
    expect(regulatorSourceFor('licensee')).toBe('licensee');
    expect(regulatorSourceFor('application')).toBeNull();
    expect(regulatorSourceFor(undefined)).toBeNull();
  });

  it('accepts only well-formed module and action names', () => {
    expect(ruleModuleAction({ module: 'user_management', action: 'create' }))
      .toEqual({ module: 'user_management', action: 'create' });
    expect(ruleModuleAction({ module: "x'; drop", action: 'create' })).toBeNull();
    expect(ruleModuleAction({ module: 'user_management' })).toBeNull();
  });

  it('the dispatcher never takes the regulator from the request for this rule', () => {
    const { readFileSync } = require('node:fs');
    const src: string = readFileSync('supabase/functions/dispatch-notification-event/index.ts', 'utf8');
    const start = src.indexOf('case "regulator_permission_holders"');
    const end = src.indexOf('case "regulator_team"', start);
    expect(start).toBeGreaterThan(-1);
    expect(end).toBeGreaterThan(start);
    const block = src.slice(start, end);
    expect(block).not.toContain('payload');
    expect(block).toContain('FALLBACK_LOG_REASON');
  });
});

describe('Licensee Web Users: offering a Primary User follows the server status', async () => {
  const { primaryUserChoice } = await import('@/lib/institutionPrimaryUser');
  const idle = { isLoading: false, isError: false };
  it('allows it only on an explicit "missing" answer', () => {
    expect(primaryUserChoice('e1', 'missing', idle)).toEqual({ allowed: true });
  });
  it('refuses when the institution has one, whatever the account labels say', () => {
    expect(primaryUserChoice('e1', 'present', idle)).toMatchObject({ allowed: false, reason: 'exists' });
  });
  it('refuses while loading, on a failed read and with no institution chosen', () => {
    expect(primaryUserChoice('e1', undefined, { isLoading: true, isError: false })).toMatchObject({ allowed: false, reason: 'checking' });
    expect(primaryUserChoice('e1', undefined, idle)).toMatchObject({ allowed: false, reason: 'checking' });
    expect(primaryUserChoice('e1', 'missing', { isLoading: false, isError: true })).toMatchObject({ allowed: false, reason: 'unavailable' });
    expect(primaryUserChoice('', 'missing', idle)).toMatchObject({ allowed: false, reason: 'no_institution' });
  });
  it('the screen no longer infers the position from role or user_type', async () => {
    const { readFileSync } = await import('node:fs');
    const src = readFileSync('src/pages/admin/ManageWebUsers.tsx', 'utf8');
    const save = src.slice(src.indexOf('const handleSave'), src.indexOf('const role = form.user_type'));
    expect(save).toContain('primaryChoice.allowed');
    expect(save).not.toMatch(/licensee_primary|users\.some/);
  });
});

describe('approval result after a final approval', () => {
  it('is drawn on the completed-workflow view too, so the Primary User notice is not lost', async () => {
    const { readFileSync } = await import('node:fs');
    const src = readFileSync('src/components/applications/WorkflowPanel.tsx', 'utf8');
    const declared = src.indexOf('const approvalResultDialog = (');
    const terminal = src.indexOf('\n  if (isTerminal) {');
    expect(declared).toBeGreaterThan(-1);
    expect(declared).toBeLessThan(terminal);
    const terminalBranch = src.slice(terminal, src.indexOf('if (!currentStep) {', terminal));
    expect(terminalBranch).toContain('{approvalResultDialog}');
    expect(src.split('{approvalResultDialog}').length - 1).toBe(2);
  });
});

describe('Generate licence result (Approved Licensees)', () => {
  it('warns with the Web Users link only when the server says a Primary User is required', () => {
    expect(generatedLicenceWarning({ success: true, primary_user_required: true, licensee_id: ENTITY })).toEqual({
      text: PRIMARY_USER_REQUIRED_TEXT,
      webUsersPath: `/admin/licensees/${ENTITY}?tab=web-users`,
    });
  });
  it('adds nothing when a Primary User exists or the answer is not an explicit yes', () => {
    expect(generatedLicenceWarning({ success: true, primary_user_required: false, licensee_id: ENTITY })).toBeNull();
    expect(generatedLicenceWarning({ success: true, licensee_id: ENTITY })).toBeNull();
    expect(generatedLicenceWarning({ primary_user_required: 'true', licensee_id: ENTITY })).toBeNull();
    expect(generatedLicenceWarning(null)).toBeNull();
  });
  it('warns without a link when the institution id is missing', () => {
    expect(generatedLicenceWarning({ primary_user_required: true })).toEqual({ text: PRIMARY_USER_REQUIRED_TEXT, webUsersPath: null });
    expect(generatedLicenceWarning({ primary_user_required: true, licensee_id: '  ' })?.webUsersPath).toBeNull();
  });
  it('the screen takes its warning from this rule', async () => {
    const { readFileSync } = await import('node:fs');
    const src = readFileSync('src/pages/admin/ApprovedLicensees.tsx', 'utf8');
    expect(src).toContain('generatedLicenceWarning(res.data)');
    expect(src).not.toContain('res.data.primary_user_required');
  });
});
