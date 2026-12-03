import { describe, expect, it } from 'vitest';
import { sanitizeMessageHtml } from '@/lib/sanitizeMessageHtml';

describe('sanitizeMessageHtml', () => {
  it('keeps composer formatting', () => {
    expect(sanitizeMessageHtml('<p><strong>Dear</strong> officer</p><ul><li>one</li></ul>')).toBe(
      '<p><strong>Dear</strong> officer</p><ul><li>one</li></ul>',
    );
  });
  it.each([
    '<img src=x onerror=alert(1)>',
    '<p onclick=alert(1)>hello</p>',
    '<svg/onload=alert(1)>',
    '<a href="javascript:alert(1)">x</a>',
    '<iframe src="https://example.org"></iframe>',
    '<script>alert(1)</script>',
    '<p style="background:url(javascript:alert(1))">x</p>',
    '<form action="https://example.org"><input name="p"></form>',
  ])('removes active content: %s', (payload) => {
    const out = sanitizeMessageHtml(payload);
    expect(out).not.toMatch(/on\w+\s*=|javascript:|<script|<iframe|<img|<svg|<form|<input|style=/i);
  });
  it('keeps a web link and forces it to open safely', () => {
    const out = sanitizeMessageHtml('<a href="https://example.org/a" target="_self">link</a>');
    expect(out).toContain('href="https://example.org/a"');
    expect(out).toContain('rel="noopener noreferrer nofollow"');
    expect(out).not.toContain('_self');
  });
});
