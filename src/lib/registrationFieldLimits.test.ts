import { describe, it, expect } from 'vitest';
import { registrationMaxLength, registrationTextError, registrationTypingNote, isValidEmailFormat } from './registrationFieldLimits';

describe('registration character limits', () => {
  it('limits a post code to 12 characters and a plain format', () => {
    const f = { type: 'text', label: 'Post Code' };
    expect(registrationMaxLength(f)).toBe(12);
    expect(registrationTextError(f, 'bvvbb6654654654564656545645')).toBe('Maximum 12 characters');
    expect(registrationTextError(f, 'LC04 101')).toBeNull();
    expect(registrationTextError(f, 'AB#12')).not.toBeNull();
  });
  it('limits an address line to 100 characters', () => {
    const f = { type: 'text', label: 'Number, Street, and Room/Suite no' };
    expect(registrationMaxLength(f)).toBe(100);
    expect(registrationTextError(f, 'h'.repeat(101))).toBe('Maximum 100 characters');
    expect(registrationTextError(f, '12 Bridge Street')).toBeNull();
  });
  it('limits names and other short text to 100 characters', () => {
    expect(registrationMaxLength({ type: 'text', label: 'Applicant Name' })).toBe(100);
    expect(registrationTextError({ type: 'text', label: 'Applicant Name' }, 'a'.repeat(101))).not.toBeNull();
  });
  it('keeps a single-line answer within its ceiling even when a longer limit is configured', () => {
    expect(registrationMaxLength({ type: 'text', label: 'Applicant Name', validation: { maxLength: 200 } })).toBe(100);
    expect(registrationMaxLength({ type: 'textarea', label: 'Business plan', validation: { maxLength: 5000 } })).toBe(5000);
  });
  it('lets the form designer set a shorter limit', () => {
    const f = { type: 'text', label: 'Post Code', validation: { maxLength: 6 } };
    expect(registrationMaxLength(f)).toBe(6);
    expect(registrationTextError(f, '1234567')).toBe('Maximum 6 characters');
  });
  it('limits an email to 100 characters and requires a real address', () => {
    const f = { type: 'email', label: 'Applicant Email' };
    expect(registrationMaxLength(f)).toBe(100);
    expect(isValidEmailFormat('uyyu')).toBe(false);
    expect(isValidEmailFormat('a@b')).toBe(false);
    expect(isValidEmailFormat('name@example.com')).toBe(true);
    expect(registrationTypingNote(f, 'uyyu', false)).toBeNull();
    expect(registrationTypingNote(f, 'uyyu', true)).toMatch(/valid email/);
  });
  it('tells the applicant when the limit is reached', () => {
    const f = { type: 'text', label: 'Applicant Name' };
    expect(registrationTypingNote(f, 'a'.repeat(100), false)).toBe('Maximum 100 characters reached');
    expect(registrationTypingNote(f, 'Castries Credit Union', false)).toBeNull();
  });
});
