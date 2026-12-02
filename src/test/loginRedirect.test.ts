import { describe, expect, it } from 'vitest';
import { loginRedirectPath } from '@/lib/auth/loginRedirect';

describe('loginRedirectPath', () => {
  it('keeps the intended signed-in page', () => {
    expect(loginRedirectPath('/entity/returns')).toBe('/login?redirect=%2Fentity%2Freturns');
    expect(loginRedirectPath('/a', '?x=1', '#h')).toBe('/login?redirect=%2Fa%3Fx%3D1%23h');
  });
  it('drops the home page and unsafe addresses', () => {
    expect(loginRedirectPath('/')).toBe('/login');
    expect(loginRedirectPath('//evil.example/x')).toBe('/login');
  });
});
