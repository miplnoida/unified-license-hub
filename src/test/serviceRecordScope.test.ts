import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';

const read = (name: string) => readFileSync(`supabase/functions/${name}/index.ts`, 'utf8');

describe('backend services read only what the caller may open', () => {
  it('checks the named record before reusing or writing an AI analysis, and reads facts as the caller', () => {
    const src = read('generate-supervisory-ai-analysis');
    const check = src.indexOf("RECORD_TABLE[module]");
    expect(check).toBeGreaterThan(0);
    expect(check).toBeLessThan(src.indexOf('Reuse a stored analysis'));
    expect(src).toMatch(/assembleFacts\(\s*gate\.authClient,/);
  });
  it('refuses a prudential analysis for an institution outside the caller’s scope', () => {
    const src = read('generate-prudential-ai-analysis');
    expect(src.indexOf('can_read_prudential_entity')).toBeLessThan(src.indexOf('Reuse a cached analysis'));
  });
  it('shows rule-test results only for institutions the tester can read', () => {
    expect(read('evaluate-engine-rules')).toContain('keepReadableEntities(callerClient, candidates)');
  });
  it('limits a manual monitoring run to the person’s institutions', () => {
    expect(read('evaluate-conduct-monitoring')).toMatch(/allowedEntities && \(!ev\.entity_id \|\| !allowedEntities\.has/);
  });
  it('needs its own recovery key before the break-glass role can be granted', () => {
    const src = read('bootstrap-break-glass-admin');
    expect(src.indexOf('BREAK_GLASS_RECOVERY_KEY')).toBeLessThan(src.indexOf('createUser'));
  });
});

describe('notices raised by a signed-in caller', () => {
  const src = read('dispatch-notification-event');
  it('never carry links, sender names or free wording chosen by an outside caller', () => {
    for (const key of ['app_url', 'cta_url', 'actor_name', 'reviewer_name']) expect(src).toContain(`"${key}"`);
    expect(src).toContain('stripFreeTextNotificationFields(');
    expect(src).toMatch(/vars\.actor_id = callerId/);
  });
  it('cannot announce a review outcome', () => {
    expect(src).toMatch(/!__workerGate\.ok && isServerOnlyOutcomeEvent\(eventName\)/);
  });
});
