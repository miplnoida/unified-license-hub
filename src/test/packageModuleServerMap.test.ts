import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { PACKAGE_FEATURES } from '@/lib/subscriptionPackages';

/**
 * The server refuses a switched-off module using its own list of modules
 * (migration 0298). The screens hide modules using PACKAGE_FEATURES. If the two
 * lists drift apart, a hidden module could still be accepted by the server.
 */
const sql = readFileSync(resolve(__dirname, '../../drizzle/migrations/0298_m19_package_switch_enforced_by_server.sql'), 'utf8');
const block = sql.slice(sql.indexOf('INSERT INTO public.system_package_module'), sql.indexOf('ON CONFLICT (module_key)'));
const server = new Map<string, { feature: string; tier: string }>();
for (const m of block.matchAll(/\('([a-z_]+)','([a-z_]+)','(PACKAGE_[ABC])'\)/g)) server.set(m[1], { feature: m[2], tier: m[3] });

describe('server module list matches the package feature list', () => {
  it('lists every switchable module the screens know, under the same feature and package', () => {
    for (const f of PACKAGE_FEATURES.filter((x) => x.tier)) {
      for (const mod of f.modules as string[]) {
        expect(server.get(mod), `module ${mod}`).toEqual({ feature: f.key, tier: f.tier });
      }
    }
  });
  it('never lists a platform-core module, so core can never be switched off', () => {
    const core = PACKAGE_FEATURES.filter((x) => !x.tier).flatMap((x) => x.modules as string[]);
    for (const mod of core) expect(server.has(mod), `core module ${mod}`).toBe(false);
  });
  it('maps Fit & Proper sub-areas to the Fit & Proper feature', () => {
    for (const mod of ['fit_and_proper_appeals', 'fit_and_proper_monitoring', 'fit_and_proper_determinations', 'fit_and_proper_conditions']) {
      expect(server.get(mod)?.feature).toBe('fit_proper');
    }
  });
});
