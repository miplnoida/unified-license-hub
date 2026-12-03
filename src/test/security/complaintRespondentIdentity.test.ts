import { describe, expect, it } from 'vitest';
import { screenRespondents } from '../../../supabase/functions/public-complaint-intake/respondentIdentity';

// Monitoring finding: a public complaint failed entirely when an extra respondent row was left empty.
const row = (over: Record<string, unknown> = {}) => ({
  is_primary: false, licensee_id: null, legal_name: null, trading_name: null, agent_name: null,
  website: null, email: null, phone: null, address: null, country: null, online_reference: null,
  service_offered: null, related_principal_licensee_id: null, related_principal_name: null, consumer_notes: null,
  ...over,
});

describe('public complaint respondents', () => {
  it('drops an empty extra respondent row and keeps the named one', () => {
    const out = screenRespondents([row({ is_primary: true, legal_name: 'Harbour Credit Union' }), row()]);
    expect(out.kept).toHaveLength(1);
    expect(out.unnamed).toBe(0);
  });
  it('reports a respondent that has details but no name', () => {
    const out = screenRespondents([row({ is_primary: true, legal_name: 'Harbour Credit Union' }), row({ phone: '758 555 0101' })]);
    expect(out.kept).toHaveLength(2);
    expect(out.unnamed).toBe(1);
  });
  it('accepts a licensed institution, trading name or agent name as identity', () => {
    const out = screenRespondents([row({ licensee_id: 'x' }), row({ trading_name: 'Quick Loans' }), row({ agent_name: 'J. Pierre' })]);
    expect(out.unnamed).toBe(0);
  });
  it('makes the first remaining respondent the primary one when the primary row was empty', () => {
    const out = screenRespondents([row({ is_primary: true }), row({ legal_name: 'Harbour Credit Union' })]);
    expect(out.kept).toHaveLength(1);
    expect(out.kept[0].is_primary).toBe(true);
  });
  it('leaves nothing when every row is empty, so the form asks who the complaint is about', () => {
    expect(screenRespondents([row(), row()]).kept).toHaveLength(0);
  });
});
