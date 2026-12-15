import { describe, expect, it } from 'vitest';
import type { NavItem, NavSection } from '@/config/navigation';
import { singlePaymentNavigation } from '@/lib/paymentNavigation';

const personal: NavItem = { key: 'nav_payments_payment_history', label: 'My Payments', href: '/payments', icon: null, roles: ['applicant', 'super_admin'] };
const finance: NavItem = { key: 'finance_payments', label: 'Application Payments', href: '/payments', icon: null, roles: ['super_admin'] };
const notifications: NavItem = { label: 'Notifications', href: '/notifications', icon: null, roles: ['applicant', 'super_admin'] };
const sections = (items: NavItem[]): NavSection[] => [{ items }];
const group = (label: string, children: NavItem[]): NavItem => ({ label, icon: null, roles: ['super_admin'], children });

describe('single payment navigation after access pruning', () => {
  it('keeps Finance and removes the personal duplicate without losing Notifications', () => {
    const result = singlePaymentNavigation(sections([group('My Work', [personal, notifications]), group('Finance', [finance])]));
    expect(result[0].items[0].children).toEqual([notifications]);
    expect(result[0].items[1].children).toEqual([finance]);
  });
  it('retains the personal link when Finance is not authorized', () => {
    expect(singlePaymentNavigation(sections([group('My Work', [personal])]))[0].items[0].children).toEqual([personal]);
  });
  it('retains Finance alone', () => {
    expect(singlePaymentNavigation(sections([finance]))[0].items).toEqual([finance]);
  });
  it('removes empty duplicate groups across sections', () => {
    const result = singlePaymentNavigation([{ items: [group('My Work', [personal])] }, { items: [finance] }]);
    expect(result).toEqual([{ items: [finance] }]);
  });
  it('leaves other routes and query-specific links unchanged', () => {
    const filtered = { ...finance, href: '/payments?status=pending' };
    const input = sections([personal, filtered, notifications]);
    expect(singlePaymentNavigation(input)).toBe(input);
  });
});