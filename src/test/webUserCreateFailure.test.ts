import { describe, expect, it } from 'vitest';
import { describeCreateWebUserFailure } from '@/lib/webUserCreateFailure';

const refusal = (status: number, body: unknown) => ({
  message: 'Edge Function returned a non-2xx status code',
  context: { status, clone: () => ({ json: async () => body }) },
});

describe('portal user creation refusal message (DEF-E3-80)', () => {
  it('never shows the raw technical message for a permission refusal', async () => {
    const message = await describeCreateWebUserFailure(null, refusal(403, { error: 'Forbidden' }));
    expect(message).toBe('You do not have permission to create portal users for this institution.');
  });

  it('keeps a specific reason the server gives with a refusal', async () => {
    const message = await describeCreateWebUserFailure(null, refusal(403, { error: 'This institution already has a Primary User.' }));
    expect(message).toBe('This institution already has a Primary User.');
  });

  it('prefers the reason returned in a successful response body', async () => {
    expect(await describeCreateWebUserFailure({ error: 'This email is already registered.' }, null)).toBe('This email is already registered.');
  });

  it('falls back to a plain message when nothing readable is returned', async () => {
    const message = await describeCreateWebUserFailure(null, { message: 'Edge Function returned a non-2xx status code' });
    expect(message).toBe('The portal user could not be created. Please try again.');
  });
});
