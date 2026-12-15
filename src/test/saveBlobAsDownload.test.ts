import { afterEach, describe, expect, it, vi } from 'vitest';
import { saveBlobAs } from '@/lib/accessCheckedFile';

describe('Download saves the file instead of opening it', () => {
  afterEach(() => vi.restoreAllMocks());

  it('hands a PDF to the browser as a generic file with its own name and no new tab', () => {
    let handed: Blob | null = null;
    URL.createObjectURL = vi.fn((b: Blob) => { handed = b; return 'blob:test'; }) as never;
    URL.revokeObjectURL = vi.fn();
    const open = vi.spyOn(window, 'open').mockImplementation(() => null);
    let anchor: HTMLAnchorElement | null = null;
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(function (this: HTMLAnchorElement) { anchor = this; });

    saveBlobAs(new Blob(['%PDF-1.4'], { type: 'application/pdf' }), 'Certificate of Incorporation.pdf');

    expect(click).toHaveBeenCalledTimes(1);
    expect(open).not.toHaveBeenCalled();
    expect(handed!.type).toBe('application/octet-stream');
    expect(handed!.size).toBe(8);
    expect(anchor!.download).toBe('Certificate of Incorporation.pdf');
    expect(anchor!.target).toBe('');
  });
});
