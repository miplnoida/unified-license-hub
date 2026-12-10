import { describe, it, expect } from 'vitest';
import { managedRegulators, resolveWorkingRegulator } from './workingRegulator';

const A = { id: 'a', name: 'A' }; const B = { id: 'b', name: 'B' }; const C = { id: 'c', name: 'C' };
const all = [A, B, C];

describe('working regulator chooser', () => {
  it('offers every active regulator to a Super Administrator', () => {
    expect(managedRegulators({ regulators: all, isSuperAdmin: true, scopes: [], profileRegulatorId: null })).toEqual(all);
  });
  it('offers nothing to an account with no configuration permission', () => {
    expect(managedRegulators({ regulators: all, isSuperAdmin: false, scopes: [{ qualified: false }], profileRegulatorId: 'a' })).toEqual([]);
  });
  it('offers only the regulators in the admin\'s scope', () => {
    expect(managedRegulators({ regulators: all, isSuperAdmin: false, scopes: [{ qualified: true, regulators: ['b'] }], profileRegulatorId: 'a' })).toEqual([B]);
  });
  it('an unscoped permission follows the officer\'s own regulator only', () => {
    expect(managedRegulators({ regulators: all, isSuperAdmin: false, scopes: [{ qualified: true, unscoped: true, regulators: [] }], profileRegulatorId: 'c' })).toEqual([C]);
    expect(managedRegulators({ regulators: all, isSuperAdmin: false, scopes: [{ qualified: true, unscoped: true, regulators: [] }], profileRegulatorId: null })).toEqual([]);
  });
  it('an all-regulators scope offers every regulator', () => {
    expect(managedRegulators({ regulators: all, isSuperAdmin: false, scopes: [{ qualified: true, all: true }], profileRegulatorId: null })).toEqual(all);
  });
  it('never offers a regulator that is not active', () => {
    expect(managedRegulators({ regulators: [A], isSuperAdmin: false, scopes: [{ qualified: true, regulators: ['a', 'zz'] }], profileRegulatorId: null })).toEqual([A]);
  });
  it('keeps a remembered choice only while it is authorised', () => {
    expect(resolveWorkingRegulator('b', all)).toBe('b');
    expect(resolveWorkingRegulator('zz', [B, C])).toBe('b');
    expect(resolveWorkingRegulator('a', [B, C], 'c')).toBe('c');
    expect(resolveWorkingRegulator('a', [])).toBeNull();
  });
});
