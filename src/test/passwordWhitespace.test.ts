import { describe, expect, it } from 'vitest';
import { passwordWhitespaceError, WHITESPACE_PASSWORD_MESSAGE } from '@/lib/passwordWhitespace';

describe('whitespace-only passwords', () => {
  it.each(['        ', '                ', '\t\n\r   ', '\u00a0\u2003\u3000'])('rejects whitespace without using length as validity', password => {
    expect(passwordWhitespaceError(password)).toBe(WHITESPACE_PASSWORD_MESSAGE);
  });
  it.each(['', 'ValidPassword42!', '  Valid Password42!  '])('leaves required checks and meaningful passwords unchanged', password => {
    expect(passwordWhitespaceError(password)).toBeNull();
  });
});