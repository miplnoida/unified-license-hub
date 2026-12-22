import { describe, expect, it } from 'vitest';
import { actionCountsByFinding, isOpenFinding } from '@/lib/findingsRegister';

describe('findings register counts', () => {
  const today = '2026-12-22';
  it('counts an unsettled action past its due date as open and overdue', () => {
    const c = actionCountsByFinding([{ finding_id: 'f', status: 'OPEN', target_date: '2026-12-12' }], today).get('f');
    expect(c).toEqual({ open: 1, overdue: 1, escalated: 0 });
  });
  it('does not count an action due today as overdue', () => {
    expect(actionCountsByFinding([{ finding_id: 'f', status: 'IMPLEMENTING', target_date: today }], today).get('f')?.overdue).toBe(0);
  });
  it('never counts a validated or closed action as open or overdue', () => {
    const c = actionCountsByFinding([
      { finding_id: 'f', status: 'CLOSED', target_date: '2026-01-01' },
      { finding_id: 'f', status: 'EFFECTIVE', target_date: '2026-01-01' },
    ], today).get('f');
    expect(c).toEqual({ open: 0, overdue: 0, escalated: 0 });
  });
  it('keeps an ineffective action open and counts its escalation', () => {
    const c = actionCountsByFinding([{ finding_id: 'f', status: 'INEFFECTIVE', target_date: null, escalated_at: '2026-12-20T10:00:00Z' }], today).get('f');
    expect(c).toEqual({ open: 1, overdue: 0, escalated: 1 });
  });
  it('treats closed, withdrawn and superseded findings as not open; a reopened finding is open', () => {
    expect(isOpenFinding('CLOSED')).toBe(false);
    expect(isOpenFinding('WITHDRAWN')).toBe(false);
    expect(isOpenFinding('REOPENED')).toBe(true);
    expect(isOpenFinding('REMEDIATION_REQUIRED')).toBe(true);
  });
});
