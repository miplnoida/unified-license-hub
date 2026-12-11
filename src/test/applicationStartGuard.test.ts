import { describe, expect, it } from 'vitest';
import { applicationStartDecision, EXISTING_APPLICATION_MESSAGE } from '@/lib/applicationStartGuard';

describe('starting an application when one already exists for the selection', () => {
  it('warns and does not create when an unfinished application exists', () => {
    expect(applicationStartDecision({ action: 'continue_draft', application_id: 'app-1' }, null)).toBe('existing_in_progress');
    expect(applicationStartDecision({ action: 'continue_draft', application_id: 'app-1' }, 'app-2')).toBe('existing_in_progress');
  });
  it('lets the applicant carry on inside that same application', () => {
    expect(applicationStartDecision({ action: 'continue_draft', application_id: 'app-1' }, 'app-1')).toBe('proceed');
  });
  it('creates a new application when nothing exists', () => {
    expect(applicationStartDecision({ action: 'allow' }, null)).toBe('proceed');
    expect(applicationStartDecision({}, null)).toBe('proceed');
  });
  it('keeps the earlier outcomes: pending payment, blocked, failed check', () => {
    expect(applicationStartDecision({ action: 'redirect_payment', application_id: 'app-1' }, null)).toBe('pending_payment');
    expect(applicationStartDecision({ action: 'block', code: 'DUPLICATE_ACTIVE' }, null)).toBe('blocked');
    expect(applicationStartDecision(null, null, true)).toBe('check_failed');
    expect(applicationStartDecision({ action: 'block' }, null, true)).toBe('blocked');
  });
  it('tells the applicant to complete the existing application', () => {
    expect(EXISTING_APPLICATION_MESSAGE).toContain('already in progress');
    expect(EXISTING_APPLICATION_MESSAGE).toContain('complete that application');
  });
});

import { findUnfinishedApplication } from '@/lib/applicationStartGuard';

describe('finding an unfinished application for the chosen sector, sub-sector and category', () => {
  const selection = { sectorId: 'sec', subSectorId: 'sub', categoryId: 'cat' };
  const row = (over: Record<string, unknown> = {}) => ({ id: 'app-1', status: 'draft', sector_id: 'sec', sub_sector_id: 'sub', category_id: 'cat', service_id: null, ...over });

  it.each(['draft', 'in_progress', 'resubmission_requested', 'query_raised', 'DRAFT'])('finds a %s application for the same selection', (status) => {
    expect(findUnfinishedApplication([row({ status })], selection, null)?.id).toBe('app-1');
  });
  it('does not count the application the applicant is already working in', () => {
    expect(findUnfinishedApplication([row()], selection, 'app-1')).toBeNull();
  });
  it('allows a new application for a different category or sub-sector', () => {
    expect(findUnfinishedApplication([row({ category_id: 'other' })], selection, null)).toBeNull();
    expect(findUnfinishedApplication([row({ sub_sector_id: 'other' })], selection, null)).toBeNull();
    expect(findUnfinishedApplication([row({ sector_id: 'other' })], selection, null)).toBeNull();
  });
  it('ignores finished, cancelled and post-licence records', () => {
    for (const status of ['approved', 'rejected', 'cancelled', 'withdrawn']) {
      expect(findUnfinishedApplication([row({ status })], selection, null)).toBeNull();
    }
    expect(findUnfinishedApplication([row({ service_id: 'svc' })], selection, null)).toBeNull();
  });
  it('allows the first application when none exists', () => {
    expect(findUnfinishedApplication([], selection, null)).toBeNull();
    expect(findUnfinishedApplication(null, selection, null)).toBeNull();
  });
});
