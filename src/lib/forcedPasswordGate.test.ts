import { describe, it, expect } from 'vitest';
import { forcedPasswordGate } from './forcedPasswordGate';

describe('required password change gate', () => {
  const forced = { forcePasswordChange: true };
  it('sends every other page to the password screen', () => {
    for (const p of ['/dashboard', '/documents/registry', '/profile', '/admin', '/change-password/x']) {
      expect(forcedPasswordGate(forced, p)).toBe('redirect_to_password_screen');
    }
  });
  it('shows the password screen on its own, without the menu', () => {
    expect(forcedPasswordGate(forced, '/change-password')).toBe('password_screen_only');
  });
  it('leaves accounts without the requirement alone', () => {
    expect(forcedPasswordGate({ forcePasswordChange: false }, '/dashboard')).toBe('open');
    expect(forcedPasswordGate(null, '/dashboard')).toBe('open');
  });
});
