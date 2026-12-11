import { describe, expect, it } from 'vitest';
import {
  formatRunAmount, isLegacySnapshot, runMemberStatusLabel, runWarningText, unavailableDetail,
} from '@/lib/groupConsolidation';

describe('PRU-21 consolidation run display rules', () => {
  it('treats a snapshot with no run behind it as the earlier method', () => {
    expect(isLegacySnapshot({ latest_run_id: null })).toBe(true);
    expect(isLegacySnapshot({})).toBe(true);
    expect(isLegacySnapshot({ latest_run_id: 'run-1' })).toBe(false);
    expect(isLegacySnapshot(null)).toBe(false);
  });

  it('names the members and currencies when an amount is not summed across currencies', () => {
    expect(unavailableDetail({
      status: 'NOT_AVAILABLE',
      reason: 'Not available: members report in different currencies',
      reason_members: [{ name: 'Bank A', currency: 'XCD' }, { name: 'Bank B', currency: 'USD' }],
    })).toBe('Not available: members report in different currencies: Bank A (XCD), Bank B (USD)');
  });

  it('names the members missing each input when a ratio is withheld', () => {
    expect(unavailableDetail({
      status: 'NOT_AVAILABLE',
      reason: 'Not available: the inputs were not reported by the same members',
      missing: [
        { input: 'TOTAL_CAPITAL', label: 'Total capital', members: [] },
        { input: 'RWA', label: 'Risk-weighted assets', members: ['Bank C'] },
      ],
    })).toBe('Not available: the inputs were not reported by the same members: Risk-weighted assets not reported by Bank C');
  });

  it('gives no reason for a line that carries a figure', () => {
    expect(unavailableDetail({ status: 'AVAILABLE', reason: null })).toBeNull();
  });

  it('labels equity-method members as not consolidated line by line', () => {
    expect(runMemberStatusLabel('equity_not_consolidated')).toBe('Equity method — not consolidated line by line');
    expect(runMemberStatusLabel('summed')).toBe('Summed');
  });

  it('words a warning with its measurement and members', () => {
    expect(runWarningText({ code: 'X', message: 'Nothing was taken off.', measurement: 'TOTAL_CAPITAL', members: ['Bank A', null] }))
      .toBe('Nothing was taken off. Measurement: TOTAL_CAPITAL. Member: Bank A.');
  });

  it('shows no figure as a dash and never a zero', () => {
    expect(formatRunAmount(null, 'XCD')).toBe('—');
    expect(formatRunAmount(1500, 'XCD')).toBe('XCD 1,500');
    expect(formatRunAmount(13)).toBe('13');
  });
});
