import { describe, expect, it } from 'vitest';
import { ckeditorLicensed, CKEDITOR_LICENSE_KEY } from '@/lib/ckeditorLicense';
import { policySafeStyle, sanitizePolicyHtml } from '@/lib/sanitizePolicyHtml';

describe('CKEditor licence', () => {
  it('runs CKEditor only with the organisation’s own licence key', () => {
    expect(ckeditorLicensed('')).toBe(false);
    expect(ckeditorLicensed('  ')).toBe(false);
    expect(ckeditorLicensed('GPL')).toBe(false);
    expect(ckeditorLicensed('eyJhbGciOiJFUzI1NiJ9.sample')).toBe(true);
    expect(ckeditorLicensed(CKEDITOR_LICENSE_KEY)).toBe(CKEDITOR_LICENSE_KEY.trim() !== '');
  });
});

describe('formatting kept when page content is displayed', () => {
  it('keeps font, colour, alignment and table formatting', () => {
    const html = sanitizePolicyHtml(
      '<p style="text-align:center"><span style="color:hsl(0, 75%, 60%);background-color:#ffff00;font-size:18px;font-family:\'Courier New\', Courier, monospace">Text</span> <s>old</s></p>'
      + '<figure class="table" style="width:60%"><table style="border:1px solid #000"><tbody><tr><td style="background-color:#eee;vertical-align:top">A</td></tr></tbody></table></figure>',
    );
    expect(html).toContain('text-align: center');
    expect(html).toContain('color: hsl(0, 75%, 60%)');
    expect(html).toContain('background-color: #ffff00');
    expect(html).toContain('font-size: 18px');
    expect(html).toContain('Courier New');
    expect(html).toContain('<s>old</s>');
    expect(html).toContain('<figure style="width: 60%">');
    expect(html).toContain('border: 1px solid #000');
    expect(html).not.toContain('class=');
  });

  it('removes anything that could run or load content', () => {
    expect(policySafeStyle('background-image:url(https://x.test/a.png); color:red')).toBe('color: red');
    expect(policySafeStyle('position:fixed; width:expression(alert(1))')).toBe('');
    const html = sanitizePolicyHtml('<p style="color:red" onclick="alert(1)">Hi<script>alert(1)</script><img src=x onerror=alert(1)></p><a href="javascript:alert(1)">x</a>');
    expect(html).toBe('<p style="color: red">Hi</p><a target="_blank" rel="noopener noreferrer">x</a>');
  });
});
