import { describe, it, expect } from 'vitest';
import { registrationMaxLength, registrationTextError, registrationTypingNote, isValidEmailFormat } from './registrationFieldLimits';
import { parse } from 'tldts';
import { publicEmailFormat } from '../../supabase/functions/_shared/emailAddressFormat';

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
  it.each([
    'person@-example.com', 'person@example-.com', 'person@exam_ple.com',
    'person@example..com', 'person@example.c', 'person@example.123',
    'person@example.com.', 'person@.com', '.person@example.com',
    'articontact@yohghghgmail.comkjkjkjkjkkjkjkj',
    'person@example.notarealtld',
    'person.@example.com', 'per..son@example.com',
    `person@${'a'.repeat(64)}.com`, `${'a'.repeat(65)}@example.com`,
  ])('rejects malformed email/domain %s', value => {
    expect(isValidEmailFormat(value)).toBe(false);
    expect(registrationTypingNote({ type: 'email' }, value, true)).not.toBeNull();
  });
  it.each(['person@example.com', 'first.last+tag@sub.example.co.uk', 'person@credit-union.com', ' person@example.com '])('accepts well-formed email %s', value => {
    expect(isValidEmailFormat(value)).toBe(true);
    expect(registrationTypingNote({ type: 'email' }, value, true)).toBeNull();
  });
  it('rejects the screenshot domain with the server-shared rule', () => {
    expect(publicEmailFormat('articontact@yohghghgmail.comkjkjkjkjkkjkjkj', parse, true)).toBe(false);
    expect(publicEmailFormat('person@example.com', parse, true)).toBe(true);
  });
  it('preserves only the existing reserved QA domain exception', () => {
    expect(isValidEmailFormat('qa-e4-maker@qa.olras.invalid')).toBe(true);
    expect(isValidEmailFormat('person@other.invalid')).toBe(false);
    expect(publicEmailFormat('qa-e4-maker@qa.olras.invalid', parse)).toBe(false);
  });
});
