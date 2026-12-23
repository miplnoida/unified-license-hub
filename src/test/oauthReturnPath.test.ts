import { describe, expect, it } from 'vitest';
import { oauthReturnPath } from '@/lib/oauth-return-path';

describe('oauthReturnPath', () => {
  it('keeps a same-site path with its query', () => {
    expect(oauthReturnPath('/.lovable/oauth/consent?authorization_id=abc')).toBe('/.lovable/oauth/consent?authorization_id=abc');
  });
  it.each(['//evil.example', '/\\evil.example/', 'https://evil.example', '/a\nb', '', null])('refuses %j', (v) => {
    expect(oauthReturnPath(v, '/dashboard')).toBe('/dashboard');
  });
});
