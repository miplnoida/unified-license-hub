import { describe, it, expect, vi } from 'vitest';
import { resolveMembershipCapabilities } from '@/lib/returns/membershipCapabilities';

const ALL = ['view_status', 'prepare_filing', 'submit', 'upload_documents', 'respond_rfi', 'pay', 'manage_users'] as const;

describe('institution user returns capabilities', () => {
  it('lets a Filing User (not the Primary User) prepare and submit a return', async () => {
    const granted = new Set(['prepare_filing', 'respond_rfi', 'submit', 'upload_documents', 'view_status']);
    const caps = await resolveMembershipCapabilities(ALL, false, async (c) => granted.has(c));
    expect(caps).toContain('prepare_filing');
    expect(caps).toContain('submit');
    expect(caps).not.toContain('manage_users');
    expect(caps).not.toContain('pay');
  });

  it('keeps a Viewer read-only', async () => {
    const caps = await resolveMembershipCapabilities(ALL, false, async (c) => c === 'view_status');
    expect(caps).toEqual(['view_status']);
  });

  it('gives the Primary Representative every capability without asking', async () => {
    const ask = vi.fn(async () => false);
    const caps = await resolveMembershipCapabilities(ALL, true, ask);
    expect(caps).toEqual([...ALL]);
    expect(ask).not.toHaveBeenCalled();
  });
});
