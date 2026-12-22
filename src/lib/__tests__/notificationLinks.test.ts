import { describe, it, expect } from 'vitest';
import { audienceSafeNotificationLink, displayNotificationMessage } from '../notificationLinks';

describe('audienceSafeNotificationLink', () => {
  it('sends external users from admin registration links to Registration Status', () => {
    expect(audienceSafeNotificationLink('/admin/registrations/abc', false)).toBe('/registration-status');
  });
  it('drops other admin links for external users', () => {
    expect(audienceSafeNotificationLink('/admin/forms/1', false)).toBeNull();
  });
  it('keeps application links for external users and admin links for staff', () => {
    expect(audienceSafeNotificationLink('/applications/x', false)).toBe('/applications/x');
    expect(audienceSafeNotificationLink('/admin/registrations/abc', true)).toBe('/admin/registrations/abc');
  });
  it('opens a correspondence thread in the institution portal for external users, the workspace for staff', () => {
    const id = '0803de28-2098-4f3b-a97b-69ca1a290079';
    expect(audienceSafeNotificationLink(`/correspondence/${id}`, false)).toBe(`/entity/correspondence/${id}`);
    expect(audienceSafeNotificationLink(`/correspondence/${id}`, true)).toBe(`/correspondence/${id}`);
    expect(audienceSafeNotificationLink(`/correspondence/manager?thread=${id}`, false)).toBe(`/entity/correspondence/${id}`);
    expect(audienceSafeNotificationLink(`/correspondence/manager?thread=${id}`, true)).toBe(`/correspondence/${id}`);
  });
  it('fills blank outcome', () => {
    expect(displayNotificationMessage('Outcome: .')).toBe('Outcome: see the decision letter.');
  });
});
