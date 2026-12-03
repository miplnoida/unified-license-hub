import { describe, expect, it, vi } from 'vitest';
import { fileScopeDecision, returnScopeDecision } from '../../../supabase/functions/_shared/recordScope';

// Owner rule (DS-3, DS-4, DS-5): holding a module permission never entitles a caller to a
// named return or uploaded file; the record itself must be readable by that caller.
const officer = '11111111-1111-4111-8111-111111111111';
const ownReturn = '22222222-2222-4222-8222-222222222222';
const otherRegulatorReturn = '33333333-3333-4333-8333-333333333333';
const otherInstitutionReturn = '44444444-4444-4444-8444-444444444444';
const unknownReturn = '55555555-5555-4555-8555-555555555555';

const databaseRule = (readable: string[]) =>
  vi.fn(async (fn: string, args: Record<string, unknown>) => ({
    data: fn === 'can_read_return_filed' && args._user_id === officer && readable.includes(String(args._return_id)),
    error: null,
  }));

describe('filed return scope for analysis and evaluation', () => {
  it('allows a return the officer may read', async () => {
    expect(await returnScopeDecision(databaseRule([ownReturn]), officer, ownReturn)).toBe('allowed');
  });
  it("refuses another regulator's return", async () => {
    expect(await returnScopeDecision(databaseRule([ownReturn]), officer, otherRegulatorReturn)).toBe('forbidden');
  });
  it("refuses another institution's return", async () => {
    expect(await returnScopeDecision(databaseRule([ownReturn]), officer, otherInstitutionReturn)).toBe('forbidden');
  });
  it('refuses an unknown return the same way as one out of scope', async () => {
    expect(await returnScopeDecision(databaseRule([ownReturn]), officer, unknownReturn)).toBe('forbidden');
  });
  it('refuses a malformed id without asking the database', async () => {
    const rpc = databaseRule([ownReturn]);
    expect(await returnScopeDecision(rpc, officer, "x' or 1=1")).toBe('forbidden');
    expect(await returnScopeDecision(rpc, officer, undefined)).toBe('forbidden');
    expect(rpc).not.toHaveBeenCalled();
  });
  it('refuses when the rule cannot be evaluated', async () => {
    expect(await returnScopeDecision(async () => ({ data: true, error: { message: 'down' } }), officer, ownReturn)).toBe('forbidden');
    expect(await returnScopeDecision(async () => { throw new Error('down'); }, officer, ownReturn)).toBe('forbidden');
    expect(await returnScopeDecision(async () => ({ data: 'true', error: null }), officer, ownReturn)).toBe('forbidden');
  });
});

describe('uploaded file scope for document extraction', () => {
  const ownFile = '66666666-6666-4666-8666-666666666666';
  const otherFile = '77777777-7777-4777-8777-777777777777';
  const callerRead = async (id: string) => ({ data: id === ownFile ? { id } : null, error: null });

  it('allows a file the caller can read under the database rules', async () => {
    expect(await fileScopeDecision(callerRead, ownFile)).toBe('allowed');
  });
  it('refuses a file the caller cannot read', async () => {
    expect(await fileScopeDecision(callerRead, otherFile)).toBe('forbidden');
  });
  it('refuses when the read returns a different row, fails or throws', async () => {
    expect(await fileScopeDecision(async () => ({ data: { id: otherFile }, error: null }), ownFile)).toBe('forbidden');
    expect(await fileScopeDecision(async () => ({ data: { id: ownFile }, error: { message: 'x' } }), ownFile)).toBe('forbidden');
    expect(await fileScopeDecision(async () => { throw new Error('x'); }, ownFile)).toBe('forbidden');
  });
  it('refuses a malformed id', async () => {
    expect(await fileScopeDecision(callerRead, 'not-an-id')).toBe('forbidden');
  });
});
