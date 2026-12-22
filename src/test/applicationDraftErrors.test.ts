import { describe, expect, it } from 'vitest';
import { applicationDraftCreateMessage } from '@/lib/applicationDraftErrors';

describe('wording when a new application cannot be started', () => {
  it('explains that an approved registration is needed, without the server code or a sign-out hint', () => {
    const text = applicationDraftCreateMessage(
      'REGISTRATION_HANDOFF_REQUIRED: A new licence application requires an approved registration handoff.',
      '42501',
    );
    expect(text).toContain('after your registration has been approved');
    expect(text).not.toMatch(/REGISTRATION_HANDOFF_REQUIRED|sign out/i);
  });
  it('never shows a raw access-rule message', () => {
    const text = applicationDraftCreateMessage('new row violates row-level security policy for table "applications"', '42501');
    expect(text).not.toMatch(/row-level security/i);
    expect(text).toContain('not allowed to start this application');
  });
  it('keeps an ordinary failure reason readable', () => {
    expect(applicationDraftCreateMessage('SECTOR_NOT_ACTIVE: The selected sector is not open for applications.'))
      .toBe('Failed to create application: The selected sector is not open for applications.');
  });
});
