import { describe, it, expect } from 'vitest';
import { postLicenceRefusal } from './postLicenceRefusal';

describe('post-licence request refusal shown to the user', () => {
  it('explains a licence held under another record and names the licence', () => {
    const r = postLicenceRefusal(new Error('LICENSE_ENTITY_MISMATCH: The selected licence does not belong to the selected entity.'), 'LIC-2026-000001');
    expect(r.title).toBe('This licence is not recorded under your institution');
    expect(r.detail).toContain('LIC-2026-000001');
    expect(r.detail).toContain('nothing was saved');
  });
  it('explains a service that is not a post-licence service', () => {
    expect(postLicenceRefusal({ message: 'POST_LICENSE_SERVICE_NOT_APPLICABLE: The selected service is not a post-licence or renewal service.' }).title)
      .toBe('This service cannot be requested for a licence yet');
  });
  it('never shows a raw refusal code for an unknown reason', () => {
    const r = postLicenceRefusal(new Error('SOME_NEW_CODE: Something specific happened.'));
    expect(r.detail).toBe('Something specific happened.');
    expect(r.title).not.toMatch(/[A-Z]_[A-Z]/);
  });
  it('always gives a next step when the server says nothing', () => {
    expect(postLicenceRefusal(undefined).detail.length).toBeGreaterThan(10);
  });
});
