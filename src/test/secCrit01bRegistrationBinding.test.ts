import { describe, it, expect, vi, beforeEach } from 'vitest';
import { readFileSync } from 'node:fs';

const invoke = vi.fn();
vi.mock('@/integrations/supabase/client', () => ({
  supabase: {
    functions: { invoke: (...a: unknown[]) => invoke(...a) },
    storage: { from: () => ({ createSignedUrl: async () => ({ data: null }) }) },
  },
}));

import {
  getRegistrationCapability,
  setRegistrationJourneyEmail,
  registrationUploadCapabilityForSubmit,
} from '@/lib/registrationFileAccess';

describe('SEC-CRIT-01B registration-bound upload capability', () => {
  beforeEach(() => { localStorage.clear(); invoke.mockReset(); setRegistrationJourneyEmail(null); });

  it('refuses to issue a capability before the email journey is verified', async () => {
    await expect(getRegistrationCapability()).rejects.toThrow(/verify your email/i);
    expect(invoke).not.toHaveBeenCalled();
  });

  it('issues for the verified journey email and presents it at submission', async () => {
    invoke.mockResolvedValue({ data: { capability_id: '11111111-1111-1111-1111-111111111111', secret: 'a'.repeat(64), expires_at: '2999-01-01', journey_email: 'x@y.z' } });
    setRegistrationJourneyEmail('X@Y.z');
    await getRegistrationCapability();
    expect(invoke).toHaveBeenCalledWith('registration-file-access', { body: { action: 'issue', email: 'x@y.z', client_binding: expect.stringMatching(/^[A-Za-z0-9_-]{32,128}$/) } });
    expect(registrationUploadCapabilityForSubmit()?.capability_id).toBe('11111111-1111-1111-1111-111111111111');
  });

  it('server function requires journey, durable file record and registration match', () => {
    const src = readFileSync('supabase/functions/registration-file-access/index.ts', 'utf8');
    expect(src).toContain("journey_not_verified");
    expect(src).toContain("from('registration_upload_files')");
    expect(src).toContain("registration_mismatch");
    const reg = readFileSync('supabase/functions/register-pre-licensee/index.ts', 'utf8');
    // SEC-CRIT-01C: evidence is validated before any account is created and
    // bound inside the registration insert transaction (no post-insert bind).
    expect(reg).toContain("registration_evidence_check");
    expect(reg).toContain("upload_capability_proof: capabilityHash");
    expect(reg).toContain("EVIDENCE_BINDING_FAILED");
    expect(reg).toContain("deleteUser");
    expect(reg).not.toContain("registration_upload_capability_bind");
    // Missing, expired and other-browser OTPs deliberately share a refusal,
    // preventing disclosure of an address's verification state.
    expect(src).toContain("Date.parse(otp.verified_at as string) >= Date.now() - 24 * 3600 * 1000");
    expect(src).toContain("bindingAccepts(");
    expect(src).toContain("if (!otp || !usable) return json({ error: 'journey_not_verified' })");
  });
});
