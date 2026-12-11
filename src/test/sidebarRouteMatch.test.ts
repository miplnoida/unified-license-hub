import { describe, expect, it } from 'vitest';
import { isSidebarPathActive, isSidebarRepeatClick } from '@/lib/sidebarRouteMatch';

const click = { button: 0, ctrlKey: false, metaKey: false, shiftKey: false, altKey: false };
const location = { pathname: '/admin/forms', search: '', hash: '' };

describe('sidebar route selection', () => {
  it('selects Admin Control Panel on its index only', () => {
    expect(isSidebarPathActive('/admin', '/admin')).toBe(true);
    expect(isSidebarPathActive('/admin', '/admin/config/licensing-registration')).toBe(false);
    expect(isSidebarPathActive('/admin', '/admin/forms')).toBe(false);
  });
  it('retains detail selection without matching sibling prefixes', () => {
    expect(isSidebarPathActive('/admin/forms', '/admin/forms/123')).toBe(true);
    expect(isSidebarPathActive('/admin/forms', '/admin/forms-other')).toBe(false);
    expect(isSidebarPathActive('/', '/admin')).toBe(false);
    expect(isSidebarPathActive(undefined, '/admin')).toBe(false);
  });
  it('matches the pathname independently of query and fragment', () => {
    expect(isSidebarPathActive('/admin/forms?status=draft#fields', '/admin/forms')).toBe(true);
  });
});

describe('sidebar click suppression', () => {
  it('allows returning from a child page to Admin Control Panel', () => {
    expect(isSidebarRepeatClick('/admin', location, click)).toBe(false);
  });
  it('allows a selected detail destination to return to its list', () => {
    expect(isSidebarRepeatClick('/admin/forms', { ...location, pathname: '/admin/forms/123' }, click)).toBe(false);
  });
  it('suppresses only an exact same-location ordinary click', () => {
    expect(isSidebarRepeatClick('/admin/forms', location, click)).toBe(true);
    expect(isSidebarRepeatClick('/admin/roles', location, click)).toBe(false);
  });
  it('allows changed queries and fragments', () => {
    expect(isSidebarRepeatClick('/admin/forms?status=draft', location, click)).toBe(false);
    expect(isSidebarRepeatClick('/admin/forms#fields', location, click)).toBe(false);
    expect(isSidebarRepeatClick('/admin/forms', { ...location, search: '?status=draft' }, click)).toBe(false);
  });
  it.each(['ctrlKey', 'metaKey', 'shiftKey', 'altKey'] as const)('preserves %s clicks', (key) => {
    expect(isSidebarRepeatClick('/admin/forms', location, { ...click, [key]: true })).toBe(false);
  });
  it('preserves middle clicks', () => {
    expect(isSidebarRepeatClick('/admin/forms', location, { ...click, button: 1 })).toBe(false);
  });
});