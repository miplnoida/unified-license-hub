import { describe, expect, it } from 'vitest';
import { plainPolicyRefusal } from '@/components/admin/supervisory-policy-profile/labels';

describe('policy refusal wording', () => {
  it('names the missing approval right without permission identifiers', () => {
    expect(plainPolicyRefusal('not_authorized: prudential_supervision.policy_approve for regulator QAB1 is required to approve this policy component'))
      .toBe('You do not have the right to approve this policy component for regulator QAB1.');
  });
  it('keeps the maker-checker reason and drops the machine prefix', () => {
    expect(plainPolicyRefusal('maker_checker: the person who submitted this component cannot approve it'))
      .toBe('The person who submitted this component cannot approve it');
  });
  it('explains a duplicate version label', () => {
    expect(plainPolicyRefusal('duplicate key value violates unique constraint "supervisory_policy_component_uq"'))
      .toBe('A version with this label already exists. Choose a different version label.');
  });
  it('keeps a validation reason readable', () => {
    expect(plainPolicyRefusal('validation_error: the "applies until" date cannot be earlier than the "applies from" date'))
      .toBe('The "applies until" date cannot be earlier than the "applies from" date');
  });
  it('never returns an empty message', () => {
    expect(plainPolicyRefusal('')).toBe('The server refused this action.');
  });
});
