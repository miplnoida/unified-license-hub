import { describe, expect, it } from 'vitest';
import { formatFileSize } from '@/lib/fileSize';

describe('uploaded file sizes', () => {
  it('converts 5371.1 KB to 5.25 MB', () => {
    expect(formatFileSize(5371.1 * 1024)).toBe('5.25 MB');
  });
  it('converts 4785.2 KB to 4.67 MB', () => {
    expect(formatFileSize(4785.2 * 1024)).toBe('4.67 MB');
  });
  it('uses MB at exactly 1 MB', () => {
    expect(formatFileSize(1048576)).toBe('1.00 MB');
  });
  it('keeps KB below 1 MB', () => {
    expect(formatFileSize(1048575)).toBe('1024.0 KB');
    expect(formatFileSize(512000)).toBe('500.0 KB');
  });
  it('preserves bytes for small and empty files', () => {
    expect(formatFileSize(512)).toBe('512 B');
    expect(formatFileSize(0)).toBe('0 B');
  });
  it('does not invent a size for missing or invalid metadata', () => {
    for (const value of [null, undefined, NaN, Infinity, -1]) {
      expect(formatFileSize(value)).toBe('—');
    }
  });
});