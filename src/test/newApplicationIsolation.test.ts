import { describe, it, expect } from 'vitest';
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

/**
 * P0 (2026-12-04): "New Application" must always create a separate application,
 * and saving one application must never change another one.
 * The behaviour itself is proven in the database (migration 0086, rolled back);
 * these checks keep the screen and the server routine from drifting back.
 */
const root = process.cwd();
const wizard = readFileSync(join(root, 'src/pages/NewApplication.tsx'), 'utf8');
const migrationsDir = join(root, 'drizzle/migrations');
const migration = readFileSync(
  join(migrationsDir, readdirSync(migrationsDir).find((f) => f.startsWith('0085_'))!),
  'utf8',
);

describe('new application isolation', () => {
  it('fresh applications never fetch registration classifications to prefill selections', () => {
    expect(wizard).not.toMatch(/\.from\(['"]registrations['"]\)/);
    for (const name of ['Sector', 'SubSector', 'Category']) {
      expect(wizard).toContain(`const [selected${name}, setSelected${name}] = useState('');`);
    }
  });

  it('restores saved classifications only when an application is explicitly resumed', () => {
    const hydration = wizard.slice(wizard.indexOf('const targetDraftId ='), wizard.indexOf('const handleSectorChange ='));
    expect(hydration).toMatch(/if \(!targetDraftId\) \{\s*return;/);
    expect(hydration).toContain(".eq('id', targetDraftId)");
    expect(hydration).toContain('if (d.sector_id) setSelectedSector(d.sector_id);');
    expect(hydration).toContain('if (d.sub_sector_id) setSelectedSubSector(d.sub_sector_id);');
    expect(hydration).toContain('if (d.category_id) setSelectedCategory(d.category_id);');
  });

  it('the server no longer hands back an open application of the same registration', () => {
    expect(migration).toContain("a.data->>'client_request_id' = v_token");
    expect(migration).toContain('A new application is always a new record');
    // the old lookup by registration link is the text the patch removes
    expect(migration).toContain("v_start_marker text := '-- Resume ONLY an application");
  });

  it('a save keeps stored classification and merges answers per form', () => {
    expect(migration).toMatch(/FOREACH v_key IN ARRAY ARRAY\['forms_data','form_version_ids','retired_forms_data'\]/);
    expect(migration).toContain('_data := v_app.data || _data;');
    expect(migration).toMatch(/v_classified := NULLIF\(v_app\.data->>'sector_id',''\) IS NOT NULL/);
  });

  it('the wizard is rebuilt when it stops being bound to its application', () => {
    expect(wizard).toContain('<NewApplicationWizard key={instanceRef.current} />');
    expect(wizard).toContain('client_request_id: createRequestTokenRef.current');
  });

  it('form saves send only the active form and never the classification', () => {
    // the only place the selection is written into a payload is the classification payload builder
    expect(wizard.match(/[^_]sector_id: selectedSector,/g)?.length).toBe(1);
    expect(wizard.match(/forms_data: \{ \[activeFormTemplateId\]: data \},/g)?.length).toBe(2);
    expect(wizard).not.toContain('Object.fromEntries(Object.entries(formProgressMap)');
  });

  it('a failed classification step stops the wizard instead of continuing', () => {
    expect(wizard).toMatch(/if \(!\(await syncServerFormApplicability\(applicationId, payload\.license_type\)\)\) return null;/);
    expect(wizard).toMatch(/if \(!\(await syncServerFormApplicability\(newId, payload\.license_type\)\)\) return null;/);
  });
});
