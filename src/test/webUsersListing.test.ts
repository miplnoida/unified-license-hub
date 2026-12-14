import { beforeEach, describe, expect, it, vi } from 'vitest';

const invoke = vi.hoisted(() => vi.fn());
vi.mock('@/integrations/supabase/client', () => ({ supabase: { functions: { invoke } } }));

import { loadEntityWebUsers, webUserCreateOffer } from '@/lib/webUsersListing';

const ENTITY = 'c25f633d-2b01-4e80-9b7d-0aa5a48c6402';
const primary = { id: 'u1', full_name: 'Ms. Marcia Joseph', user_type: 'primary', licensee_id: ENTITY };

describe('DEF-E4-30: institution Web Users listing', () => {
  beforeEach(() => { invoke.mockReset(); });

  it('reads the institution through the permission-checked service and shows its Primary User', async () => {
    invoke.mockResolvedValue({ data: { profiles: [primary] }, error: null });
    const result = await loadEntityWebUsers(ENTITY);
    expect(invoke).toHaveBeenCalledWith('list-web-users', { body: { licensee_id: ENTITY } });
    expect(result).toEqual({ users: [primary], error: null });
  });

  it('never lists an account that belongs to another institution', async () => {
    invoke.mockResolvedValue({ data: { profiles: [primary, { id: 'u2', user_type: 'primary', licensee_id: 'other' }] }, error: null });
    expect((await loadEntityWebUsers(ENTITY)).users.map(u => u.id)).toEqual(['u1']);
  });

  it('reports a refused or failed read as an error, not as an empty list', async () => {
    invoke.mockResolvedValue({ data: { error: 'Forbidden' }, error: null });
    expect((await loadEntityWebUsers(ENTITY)).error).toBeTruthy();
    invoke.mockResolvedValue({ data: null, error: { message: 'non-2xx' } });
    expect((await loadEntityWebUsers(ENTITY)).error).toBeTruthy();
    invoke.mockRejectedValue(new Error('network'));
    expect((await loadEntityWebUsers(ENTITY)).error).toBeTruthy();
  });

  it('offers Create Primary User only when the server says the institution has none', () => {
    expect(webUserCreateOffer('missing', null)).toBe('primary');
    expect(webUserCreateOffer('present', null)).toBe('secondary');
  });

  it('offers nothing while the list or the Primary User status is unknown', () => {
    expect(webUserCreateOffer('missing', 'unavailable')).toBeNull();
    expect(webUserCreateOffer(undefined, null)).toBeNull();
    expect(webUserCreateOffer(null, null)).toBeNull();
  });
});
