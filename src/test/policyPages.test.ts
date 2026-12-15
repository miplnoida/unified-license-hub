import { describe, expect, it } from 'vitest';
import { policyContentIsEmpty, policyPagePathForLabel, resolvePolicyLink } from '@/lib/policyPages';
import { sanitizePolicyHtml } from '@/lib/sanitizePolicyHtml';
import { isModuleEnabledWhenPackageUnavailable } from '@/lib/subscriptionPackages';
import { getModuleForPath } from '@/lib/permissionModules';

describe('managed legal pages', () => {
  it('treats markup-only and whitespace-only content as empty, so it cannot be published', () => {
    expect(policyContentIsEmpty('')).toBe(true);
    expect(policyContentIsEmpty('<p></p>')).toBe(true);
    expect(policyContentIsEmpty('<p>&nbsp; </p><h2>\u00a0</h2>')).toBe(true);
    expect(policyContentIsEmpty('<p>We collect your name.</p>')).toBe(false);
  });

  it('points existing footer and registration links at the managed pages', () => {
    expect(resolvePolicyLink('Privacy Policy', '#')).toBe('/privacy-policy');
    expect(resolvePolicyLink('Terms of Service', '#')).toBe('/terms-and-conditions');
    expect(resolvePolicyLink('Terms & Conditions', 'https://www.mishainfotech.com/terms-condition')).toBe('/terms-and-conditions');
    expect(resolvePolicyLink('Privacy Policy', 'https://www.mishainfotech.com/terms-condition')).toBe('/privacy-policy');
  });

  it('leaves other links alone', () => {
    expect(policyPagePathForLabel('Data Protection Notice')).toBeNull();
    expect(resolvePolicyLink('Accessibility', '#')).toBe('#');
    expect(resolvePolicyLink('Licence terms', '/x')).toBe('/x');
  });

  it('keeps the editor formatting and removes anything that could run', () => {
    const clean = sanitizePolicyHtml(
      '<h2 style="text-align: center; color: red" onclick="x()">Scope</h2><script>alert(1)</script>'
      + '<p><strong>a</strong> <em>b</em> <u>c</u> <a href="javascript:alert(1)">bad</a> <a href="https://example.org">ok</a></p>'
      + '<ul><li>one</li></ul><ol><li>two</li></ol><table><tbody><tr><th colspan="2">H</th></tr><tr><td>1</td><td>2</td></tr></tbody></table><img src=x onerror=alert(1)>',
    );
    expect(clean).toContain('<h2 style="text-align: center; color: red">Scope</h2>');
    expect(clean).not.toMatch(/script|onclick|onerror|javascript:|<img/i);
    expect(clean).toContain('<u>c</u>');
    expect(clean).toContain('href="https://example.org"');
    expect(clean).toContain('rel="noopener noreferrer"');
    expect(clean).toContain('<th colspan="2">H</th>');
    expect(clean).toContain('<ol><li>two</li></ol>');
  });

  it('gives Content Management its own permission area, available in every package', () => {
    expect(getModuleForPath('/settings/content')).toBe('content_management');
    expect(getModuleForPath('/settings/content/privacy-policy')).toBe('content_management');
    expect(getModuleForPath('/settings/branding')).toBe('settings');
    expect(isModuleEnabledWhenPackageUnavailable('content_management')).toBe(true);
  });
});
