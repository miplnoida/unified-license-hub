import { describe, expect, it } from 'vitest';
import { countOrUnavailable, isRespondableRequest } from '@/lib/returnRequestRespond';

describe('which return requests an institution may answer', () => {
  it('accepts open information and correction requests', () => {
    expect(isRespondableRequest({ request_kind: 'RFI', status: 'OPEN' })).toBe(true);
    expect(isRespondableRequest({ request_kind: 'CORRECTION', status: 'OPEN' })).toBe(true);
  });
  it('refuses comment, amendment and extension requests', () => {
    for (const kind of ['COMMENT', 'AMENDMENT', 'EXTENSION']) {
      expect(isRespondableRequest({ request_kind: kind, status: 'OPEN' })).toBe(false);
    }
  });
  it('refuses requests that are no longer open', () => {
    for (const status of ['RESPONDED', 'RESOLVED', 'CANCELLED']) {
      expect(isRespondableRequest({ request_kind: 'RFI', status })).toBe(false);
    }
  });
});

describe('overdue count that cannot be loaded', () => {
  it('is unavailable, not zero', () => {
    expect(countOrUnavailable(null)).toBeNull();
    expect(countOrUnavailable(undefined)).toBeNull();
  });
  it('keeps a real count, including zero', () => {
    expect(countOrUnavailable(0)).toBe(0);
    expect(countOrUnavailable(4)).toBe(4);
  });
});
