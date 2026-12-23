import { describe, expect, it, vi } from 'vitest';

vi.mock('@/integrations/supabase/client', () => ({ supabase: {} }));
import { describeDmsError } from '@/services/dms';

describe('document action messages', () => {
  it('names the missing right instead of saying the document is closed', () => {
    expect(describeDmsError('forbidden_action_manage_hold')).toBe('You do not have permission to perform this document action.');
    expect(describeDmsError('forbidden_action_manage_retention')).toContain('retention right');
    expect(describeDmsError('forbidden')).toBe('You do not have access to this document.');
  });
  it('explains hold, disposal and file check refusals in plain words', () => {
    expect(describeDmsError('document_on_legal_hold')).toContain('legal hold');
    expect(describeDmsError('retention_period_not_ended')).toContain('has not ended');
    expect(describeDmsError('disposal_needs_second_person')).toContain('someone other than');
    expect(describeDmsError('scan_not_clean')).toContain('file check');
    expect(describeDmsError('recheck_not_allowed: only a file whose check failed')).toContain('checked again');
  });
  it('never shows raw database text, but passes an already plain sentence through', () => {
    expect(describeDmsError('new row for relation "document_action_logs" violates check constraint')).toBe('This action could not be completed. Please try again.');
    expect(describeDmsError('The file could not be uploaded: timeout')).toBe('The file could not be uploaded: timeout');
  });
});
