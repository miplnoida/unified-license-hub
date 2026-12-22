import { describe, expect, it } from 'vitest';
import { fieldConceptDecision } from '@/lib/fieldConceptDecision';

describe('logical field binding command', () => {
  it('uses the server-supported decision when binding a concept', () => {
    expect(fieldConceptDecision('address-concept')).toBe('CONCEPT_BOUND');
  });
  it('uses capture-only when a field is unbound', () => {
    expect(fieldConceptDecision(null)).toBe('CONCEPT_CAPTURE_ONLY');
  });
});