import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';

// Rule: values typed into an application form come back after a refresh only
// when they were saved with Save Draft or Save. Nothing saves them silently.
const pages = [
  'src/pages/NewApplication.tsx',
  'src/pages/ApplicationForms.tsx',
  'src/pages/PostLicenseApplicationForms.tsx',
];

describe('unsaved application answers are not kept across a refresh', () => {
  for (const page of pages) {
    const source = readFileSync(resolve(process.cwd(), page), 'utf8');

    it(`${page} does not save when the page is refreshed or closed`, () => {
      expect(source).not.toMatch(/pagehide|beforeunload|visibilitychange/);
    });

    it(`${page} does not save automatically while typing`, () => {
      expect(source).not.toMatch(/autosave/i);
    });

    it(`${page} keeps no typed answers in browser storage`, () => {
      expect(source).not.toMatch(/(local|session)Storage\.setItem\([^)]*(answers|forms_data|formData)/i);
    });
  }
});
