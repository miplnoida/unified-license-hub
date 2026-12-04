import { describe, it, expect } from 'vitest';
import { escapeHtml } from '@/lib/licensing/decisionDocuments';

describe('print windows show stored text as text', () => {
  it('escapes markup characters', () => {
    expect(escapeHtml('<img src=x onerror="alert(1)">')).toBe('&lt;img src=x onerror=&quot;alert(1)&quot;&gt;');
  });

  it('the investigation closure memorandum escapes every record value it prints', () => {
    const sources = import.meta.glob('/src/components/conduct/ClosurePanel.tsx', { query: '?raw', import: 'default', eager: true }) as Record<string, string>;
    const text = Object.values(sources)[0];
    const start = text.indexOf('const printMemo');
    const memo = text.slice(start, text.indexOf('w.document.write(html)', start));
    const raw = [...memo.matchAll(/\$\{((?:investigation|current|b)\??\.[^}]*)\}/g)]
      .map((m) => m[1])
      // conditions and dates are not record text written into the page
      .filter((expr) => !/\?\s*`/.test(expr) && !expr.includes('toLocaleString'));
    expect(raw).toEqual([]);
  });
});
