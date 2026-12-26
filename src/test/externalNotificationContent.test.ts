import { describe, expect, it } from 'vitest';
import { externalNotificationVars } from '../../supabase/functions/dispatch-notification-event/externalContent';

describe('approved external notification content', () => {
  it('never automatically includes internal or generic remarks, including trusted payloads', () => {
    expect(externalNotificationVars({ comments: 'confidential', reason: 'internal', action_comments: 'private', internal_notes: 'secret', body_override: 'custom', application_number: 'APP-1' }, true))
      .toEqual({ application_number: 'APP-1' });
  });
  it('keeps explicitly designated external comments only from an authorised server path', () => {
    expect(externalNotificationVars({ external_comment: 'Please attach the signed statement.' }, true))
      .toEqual({ external_comment: 'Please attach the signed statement.' });
    expect(externalNotificationVars({ external_comment: 'Please attach the signed statement.' }, false)).toEqual({});
  });
  it('validates permitted text and removes markup and external links', () => {
    expect(externalNotificationVars({ external_comment: '<b>Attach</b> https://example.com/file' }, true))
      .toEqual({ external_comment: 'Attach [link removed]' });
    expect(externalNotificationVars({ external_comment: 'x'.repeat(2001) }, true)).toEqual({});
    expect(externalNotificationVars({ external_comment: 'x\u0000y' }, true)).toEqual({});
  });
});