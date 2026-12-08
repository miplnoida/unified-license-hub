import { describe, it, expect } from 'vitest';
import { registrationMaxLength, registrationTextError } from './registrationFieldLimits';

describe('registration character limits', () => {
  it('limits a post code to 12 characters and a plain format', () => {
    const f = { type: 'text', label: 'Post Code' };
    expect(registrationMaxLength(f)).toBe(12);
    expect(registrationTextError(f, 'bvvbb6654654654564656545645')).toBe('Maximum 12 characters');
    expect(registrationTextError(f, 'LC04 101')).toBeNull();
    expect(registrationTextError(f, 'AB#12')).not.toBeNull();
  });
  it('limits an address line to 200 characters', () => {
    const f = { type: 'text', label: 'Number, Street, and Room/Suite no' };
    expect(registrationMaxLength(f)).toBe(200);
    expect(registrationTextError(f, 'h'.repeat(201))).toBe('Maximum 200 characters');
    expect(registrationTextError(f, '12 Bridge Street')).toBeNull();
  });
  it('limits names and other short text to 150 characters', () => {
    expect(registrationMaxLength({ type: 'text', label: 'Applicant Name' })).toBe(150);
    expect(registrationTextError({ type: 'text', label: 'Applicant Name' }, 'a'.repeat(151))).not.toBeNull();
  });
  it('lets the form designer set a different limit', () => {
    const f = { type: 'text', label: 'Post Code', validation: { maxLength: 6 } };
    expect(registrationMaxLength(f)).toBe(6);
    expect(registrationTextError(f, '1234567')).toBe('Maximum 6 characters');
  });
});
