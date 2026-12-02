import { describe, expect, it } from 'vitest';
import {
  activePrimaryUserIds,
  secondPrimaryRefusal,
} from '../../../supabase/functions/create-web-user/primaryUserRule';

// DEF-E4-26 (owner decision): only one active Primary User is permitted per institution.
const NOW = new Date('2026-12-02T12:00:00Z');

describe('one active Primary User per institution (DEF-E4-26)', () => {
  it('refuses a second Primary User when the institution has an active Primary link', () => {
    const holders = activePrimaryUserIds([{ user_id: 'u1', is_active: true }], [], NOW);
    expect(secondPrimaryRefusal('primary', holders)?.code).toBe('PRIMARY_USER_EXISTS');
  });

  it('refuses a second Primary User when only the membership store holds one', () => {
    const holders = activePrimaryUserIds([], [{ user_id: 'u2', status: 'APPROVED', effective_to: null }], NOW);
    expect(secondPrimaryRefusal('primary', holders)?.code).toBe('PRIMARY_USER_EXISTS');
  });

  it('allows the first Primary User of an institution', () => {
    expect(secondPrimaryRefusal('primary', activePrimaryUserIds([], [], NOW))).toBeNull();
  });

  it('allows a Secondary User while a Primary User exists', () => {
    const holders = activePrimaryUserIds([{ user_id: 'u1', is_active: true }], [], NOW);
    expect(secondPrimaryRefusal('secondary', holders)).toBeNull();
  });

  it('does not count ended, revoked or inactive holders', () => {
    const holders = activePrimaryUserIds(
      [{ user_id: 'u1', is_active: false }],
      [
        { user_id: 'u2', status: 'REVOKED', effective_to: null },
        { user_id: 'u3', status: 'APPROVED', effective_to: '2026-12-01T00:00:00Z' },
      ],
      NOW,
    );
    expect(holders).toEqual([]);
    expect(secondPrimaryRefusal('primary', holders)).toBeNull();
  });
});
