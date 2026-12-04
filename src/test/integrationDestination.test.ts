import { describe, expect, it } from 'vitest';
import { addressNeedsApproval, destinationDecisionMessage, destinationHost } from '@/lib/integrationDestination';

describe('provider address approval', () => {
  it('reads the host of an https address only', () => {
    expect(destinationHost('https://API.Provider.example.com/v1')).toBe('api.provider.example.com');
    expect(destinationHost('http://api.provider.example.com')).toBeNull();
    expect(destinationHost('')).toBeNull();
  });

  it('holds a change to a different host for approval', () => {
    expect(addressNeedsApproval('https://other.example.org/in', 'api.provider.example.com')).toBe(true);
  });

  it('applies a path change on the approved host directly', () => {
    expect(addressNeedsApproval('https://api.provider.example.com/v2', 'api.provider.example.com')).toBe(false);
  });

  it('holds the first address of a new connection for approval', () => {
    expect(addressNeedsApproval('https://api.provider.example.com/v1', null)).toBe(true);
  });

  it('explains that the proposer cannot approve their own address', () => {
    expect(destinationDecisionMessage(new Error('destination_approval_needs_second_person')))
      .toMatch(/Another Super Administrator must approve/);
  });
});
