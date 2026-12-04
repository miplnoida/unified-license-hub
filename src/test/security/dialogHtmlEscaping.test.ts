import { describe, expect, it } from 'vitest';
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';

/** Dialog messages built as markup must escape every record value (stored text is never run as page markup). */
const SAFE = /^(escapeHtml\(|.*\$\{escapeHtml\(|e\(|depCount|itemCount|childCount|nonEmptyRows|[a-zA-Z.]+ === [^?]+\? '[^']*' : '[^']*'$|[a-zA-Z]+ \? `)/;

function files(dir: string, out: string[] = []): string[] {
  for (const name of readdirSync(dir)) {
    const p = join(dir, name);
    if (statSync(p).isDirectory()) {
      if (name !== 'test' && name !== 'integrations') files(p, out);
    } else if (/\.tsx?$/.test(name)) out.push(p);
  }
  return out;
}

describe('dialog markup escaping', () => {
  it('interpolates only escaped or numeric values into html: messages', () => {
    const offenders: string[] = [];
    for (const file of files('src')) {
      const lines = readFileSync(file, 'utf8').split('\n');
      lines.forEach((line, i) => {
        const inHtml = /^\s*html:/.test(line) || (/^\s*[?:]\s*`<p>/.test(line) && /html:/.test(lines.slice(Math.max(0, i - 2), i).join('\n')));
        if (!inHtml) return;
        for (const m of line.matchAll(/\$\{([^}]*)/g)) {
          if (!SAFE.test(m[1].trim())) offenders.push(`${file}:${i + 1} \${${m[1]}}`);
        }
      });
    }
    expect(offenders).toEqual([]);
  });
});
