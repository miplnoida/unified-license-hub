import { fireEvent, render, screen } from '@testing-library/react';
import { MemoryRouter } from 'react-router-dom';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { SubmissionAcknowledgement } from '@/components/applications/SubmissionAcknowledgement';
import { createSubmissionReceiptPdf } from '@/lib/submissionReceiptPdf';
import { saveBlobAs } from '@/lib/accessCheckedFile';

vi.mock('@/lib/accessCheckedFile', () => ({ saveBlobAs: vi.fn() }));

const details = { title: 'Registration Submitted', message: 'Your registration has been received and is awaiting approval.', referenceNumber: 'REG-2026-003100', submittedLabel: '2026-12-15 06:17', status: 'Pending approval', nextStep: 'The regulator will review your registration.' };

describe('submission receipt direct download', () => {
  afterEach(() => { vi.restoreAllMocks(); vi.clearAllMocks(); });

  it('clicking Download saves a non-empty PDF, without printing or opening a tab', () => {
    const print = vi.spyOn(window, 'print').mockImplementation(() => {});
    const open = vi.spyOn(window, 'open').mockImplementation(() => null);
    render(<MemoryRouter><SubmissionAcknowledgement {...details} submittedAt="2026-12-15T06:17:00Z" /></MemoryRouter>);
    fireEvent.click(screen.getByRole('button', { name: /^Download$/ }));
    expect(saveBlobAs).toHaveBeenCalledTimes(1);
    const [blob, filename] = vi.mocked(saveBlobAs).mock.calls[0];
    expect(blob.type).toBe('application/pdf');
    expect(blob.size).toBeGreaterThan(1000);
    expect(filename).toBe('submission-REG-2026-003100.pdf');
    expect(print).not.toHaveBeenCalled();
    expect(open).not.toHaveBeenCalled();
  });

  it('keeps a caller-provided stored document handler without generating another copy', () => {
    const onDownload = vi.fn();
    render(<MemoryRouter><SubmissionAcknowledgement {...details} onDownload={onDownload} /></MemoryRouter>);
    fireEvent.click(screen.getByRole('button', { name: /^Download$/ }));
    expect(onDownload).toHaveBeenCalledTimes(1);
    expect(saveBlobAs).not.toHaveBeenCalled();
  });

  it('creates an actual PDF and paginates long receipt content', async () => {
    const blob = createSubmissionReceiptPdf({ ...details, nextStep: 'Review your registration details. '.repeat(600) });
    const content = await new Promise<string>((resolve, reject) => {
      const reader = new FileReader();
      reader.onload = () => resolve(String(reader.result));
      reader.onerror = reject;
      reader.readAsText(blob);
    });
    expect(content.startsWith('%PDF-')).toBe(true);
    expect((content.match(/\/Type \/Page\b/g) || []).length).toBeGreaterThan(1);
  });
});