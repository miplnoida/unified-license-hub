import { describe, it, expect } from 'vitest';
import {
  matchPendingAddUserRequest, roleForNewSecondaryUser,
  type MembershipRoleRow, type PendingAddUserRequest,
} from '../../supabase/functions/create-web-user/pendingAccessRequest';

const ROLES: MembershipRoleRow[] = [
  { id: 'r-primary', key: 'PRIMARY_REPRESENTATIVE', label: 'Primary Representative', is_active: true, is_primary_representative: true },
  { id: 'r-filing', key: 'FILING_USER', label: 'Filing User', is_active: true, is_primary_representative: false },
  { id: 'r-viewer', key: 'VIEWER', label: 'Viewer', is_active: true, is_primary_representative: false },
  { id: 'r-old', key: 'RETIRED', label: 'Retired', is_active: false, is_primary_representative: false },
];
const req = (over: Partial<PendingAddUserRequest>): PendingAddUserRequest => ({
  id: 'q1', reference: 'UAR-2026-5F235663', subject_email: 'marcia.baptiste@qa.olras.invalid',
  requested_role_id: 'r-viewer', submitted_by: 'u1', decided_by: 'u2', decided_at: '2026-12-21T06:54:57Z', ...over,
});

describe('account creation completes an approved add-user request', () => {
  it('finds the request by email address, ignoring case and spaces', () => {
    expect(matchPendingAddUserRequest([req({})], ' Marcia.Baptiste@QA.olras.invalid ')?.reference).toBe('UAR-2026-5F235663');
  });

  it('does not match another person, and treats an underscore as a plain character', () => {
    expect(matchPendingAddUserRequest([req({ subject_email: 'marcia_baptiste@qa.olras.invalid' })], 'marciaxbaptiste@qa.olras.invalid')).toBeNull();
    expect(matchPendingAddUserRequest([req({})], 'someone.else@qa.olras.invalid')).toBeNull();
    expect(matchPendingAddUserRequest([], 'marcia.baptiste@qa.olras.invalid')).toBeNull();
  });

  it('uses the most recently decided request when there are several', () => {
    const picked = matchPendingAddUserRequest([req({ id: 'old', decided_at: '2026-12-01T00:00:00Z' }), req({ id: 'new' })], 'marcia.baptiste@qa.olras.invalid');
    expect(picked?.id).toBe('new');
  });

  it('gives the person the role the institution asked for', () => {
    expect(roleForNewSecondaryUser(req({}), ROLES)).toEqual({ role: ROLES[2], refusal: null });
  });

  it('keeps the standing default role when no request is waiting', () => {
    expect(roleForNewSecondaryUser(null, ROLES).role?.key).toBe('FILING_USER');
  });

  it('refuses instead of granting a different role when the requested role cannot be used', () => {
    for (const bad of ['r-old', 'r-primary', 'r-missing', null]) {
      const out = roleForNewSecondaryUser(req({ requested_role_id: bad }), ROLES);
      expect(out.role).toBeNull();
      expect(out.refusal).toContain('UAR-2026-5F235663');
    }
  });
});
