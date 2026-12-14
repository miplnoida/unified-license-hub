import { describe, expect, it } from 'vitest';
import { render, screen, waitFor } from '@testing-library/react';
import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { acceptUploadFiles } from '@/lib/uploadRules';

describe('UploadRuleNote', () => {
  it('shows the allowed formats, then the refusal below the field, and clears it after a valid choice', async () => {
    render(<UploadRuleNote field="note-test" rule="image" />);
    expect(screen.getByText('Allowed formats: PNG, JPG, JPEG')).toBeInTheDocument();
    expect(screen.queryByRole('alert')).toBeNull();

    await acceptUploadFiles([new File(['%PDF-1.7'], 'letter.pdf', { type: 'application/pdf' })], 'image', 'note-test');
    await waitFor(() => expect(screen.getByRole('alert')).toHaveTextContent('Invalid file format. Please upload a PNG, JPG or JPEG image.'));

    await acceptUploadFiles([new File([new Uint8Array([0xff, 0xd8, 0xff, 0xe0])], 'photo.jpg', { type: 'image/jpeg' })], 'image', 'note-test');
    await waitFor(() => expect(screen.queryByRole('alert')).toBeNull());
  });
});

describe('upload size hint', () => {
  it('shows the size limit next to the formats and never above the 20 MB transport limit', async () => {
    const { uploadMaxSizeMB, uploadSizeHint } = await import('@/lib/uploadRules');
    render(<UploadRuleNote field="size-test" maxSizeMB={uploadMaxSizeMB(5)} />);
    expect(screen.getByText('Maximum file size: 5 MB')).toBeInTheDocument();
    expect(uploadMaxSizeMB(undefined)).toBe(20);
    expect(uploadMaxSizeMB(50)).toBe(20);
    expect(uploadSizeHint(0.5)).toBe('Maximum file size: 512 KB');
    expect(uploadSizeHint(null)).toBe('');
  });
});
