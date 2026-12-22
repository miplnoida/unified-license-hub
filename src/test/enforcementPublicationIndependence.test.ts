import { describe, expect, it } from 'vitest';
import { isPublicationConflicted } from '@/components/enforcement/EnforcementPublicationPanel';

// Owner rule (2026-12-22): publication of an enforcement outcome needs an independent officer —
// never the requester, the referring officer or the officer who took the decision.
describe('enforcement publication independence', () => {
  const row = { publication_requested_by: 'req', referred_by: 'ref', opened_by: 'open', decision_authority: 'dec' };
  it('refuses the officer who requested publication', () => expect(isPublicationConflicted('req', row)).toBe(true));
  it('refuses the officer who referred the case', () => expect(isPublicationConflicted('ref', row)).toBe(true));
  it('refuses the officer who opened the case', () => expect(isPublicationConflicted('open', row)).toBe(true));
  it('refuses the officer who took the decision', () => expect(isPublicationConflicted('dec', row)).toBe(true));
  it('allows an independent officer', () => expect(isPublicationConflicted('other', row)).toBe(false));
  it('refuses when no officer is signed in', () => expect(isPublicationConflicted(null, row)).toBe(true));
});
