import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { beforeEach, describe, expect, it, vi } from 'vitest';
import { FileReviewActions } from '@/components/shared/FileReviewActions';

const mocks = vi.hoisted(() => ({ save: vi.fn(), error: vi.fn(), pdf: vi.fn() }));
vi.mock('@/lib/accessCheckedFile', () => ({ saveBlobAs: mocks.save }));
vi.mock('sonner', () => ({ toast: { error: mocks.error } }));
vi.mock('@/components/documents/PdfDocumentPreview', () => ({ PdfDocumentPreview: ({ url }: { url: string }) => { mocks.pdf(url); return null; } }));

const bytes = new Blob(['original bytes']);

beforeEach(() => {
  vi.clearAllMocks();
  vi.stubGlobal('URL', Object.assign(URL, { createObjectURL: vi.fn(() => 'blob:preview'), revokeObjectURL: vi.fn() }));
});

describe('file review actions', () => {
  it('keeps Download actionable during Preview and tracks both requests independently', async () => {
    let finishPreview: ((value: Blob) => void) | undefined;
    let finishDownload: ((value: Blob) => void) | undefined;
    const load = vi.fn()
      .mockImplementationOnce(() => new Promise<Blob>(resolve => { finishPreview = resolve; }))
      .mockImplementationOnce(() => new Promise<Blob>(resolve => { finishDownload = resolve; }));
    render(<FileReviewActions file={{ name: 'licence.pdf' }} load={load} />);
    const preview = screen.getByRole('button', { name: 'Preview licence.pdf' }) as HTMLButtonElement;
    const download = screen.getByRole('button', { name: 'Download licence.pdf' }) as HTMLButtonElement;
    const name = screen.getByRole('button', { name: 'Open preview of licence.pdf' }) as HTMLButtonElement;
    fireEvent.click(preview);
    expect(preview.disabled).toBe(true);
    expect(download.disabled).toBe(false);
    expect(name.disabled).toBe(false);
    fireEvent.click(download);
    expect(load).toHaveBeenCalledTimes(2);
    expect(download.disabled).toBe(true);
    finishDownload?.(bytes);
    await waitFor(() => expect(mocks.save).toHaveBeenCalledWith(bytes, 'licence.pdf'));
    expect(download.disabled).toBe(false);
    expect(preview.disabled).toBe(true);
    finishPreview?.(bytes);
    await screen.findByRole('dialog');
  });

  it.each(['Preview', 'Download', 'Open preview of'])('only disables the clicked %s entry point and resets after failure', async (action) => {
    let refuse: ((reason: Error) => void) | undefined;
    const load = vi.fn(() => new Promise<Blob>((_, reject) => { refuse = reject; }));
    render(<FileReviewActions file={{ name: 'scan.png' }} load={load} />);
    const controls = ['Preview', 'Download', 'Open preview of'].map(prefix =>
      screen.getByRole('button', { name: `${prefix} scan.png` }) as HTMLButtonElement);
    const selected = screen.getByRole('button', { name: `${action} scan.png` }) as HTMLButtonElement;
    fireEvent.click(selected);
    for (const control of controls) expect(control.disabled).toBe(control === selected);
    fireEvent.click(selected);
    expect(load).toHaveBeenCalledTimes(1);
    refuse?.(new Error('Access denied'));
    await waitFor(() => expect(selected.disabled).toBe(false));
    expect(mocks.error).toHaveBeenCalledWith('Access denied');
    expect(mocks.save).not.toHaveBeenCalled();
  });

  it('preserves externally disabled file access for every entry point', () => {
    const load = vi.fn();
    render(<FileReviewActions file={{ name: 'scan.png' }} load={load} disabled />);
    for (const prefix of ['Preview', 'Download', 'Open preview of']) {
      const control = screen.getByRole('button', { name: `${prefix} scan.png` }) as HTMLButtonElement;
      expect(control.disabled).toBe(true);
      fireEvent.click(control);
    }
    expect(load).not.toHaveBeenCalled();
  });

  it.each(['minutes.docx', 'MINUTES.DOC', 'budget.xlsx', 'BUDGET.XLSB', 'model.xlsm', 'memo.docm', 'old.xls'])(
    'Word and Excel (%s): no preview action, a note, and the name downloads the original', async (name) => {
      const load = vi.fn().mockResolvedValue(bytes);
      render(<FileReviewActions file={{ name }} load={load} />);
      expect(screen.queryByRole('button', { name: `Preview ${name}` })).toBeNull();
      expect(screen.getByText('Download to review this file.')).toBeTruthy();
      fireEvent.click(screen.getByText(name));
      await waitFor(() => expect(mocks.save).toHaveBeenCalledWith(bytes, name));
      fireEvent.click(screen.getByRole('button', { name: `Download ${name}` }));
      await waitFor(() => expect(mocks.save).toHaveBeenCalledTimes(2));
      expect(screen.queryByRole('dialog')).toBeNull();
    });

  it.each(['photo.JPG', 'scan.png'])('images (%s): the name and Preview open the image, Download saves the original', async (name) => {
    const load = vi.fn().mockResolvedValue(bytes);
    render(<FileReviewActions file={{ name, type: '' }} load={load} />);
    expect(screen.queryByText('Download to review this file.')).toBeNull();
    fireEvent.click(screen.getByText(name));
    expect((await screen.findByRole('img', { name })).getAttribute('src')).toBe('blob:preview');
    expect(mocks.save).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole('button', { name: 'Download file' }));
    expect(mocks.save).toHaveBeenCalledWith(bytes, name);
  });

  it('PDF: Preview renders the document and Download saves it under its name', async () => {
    const load = vi.fn().mockResolvedValue(bytes);
    render(<FileReviewActions file={{ name: 'licence.PDF' }} load={load} />);
    fireEvent.click(screen.getByRole('button', { name: 'Preview licence.PDF' }));
    await waitFor(() => expect(mocks.pdf).toHaveBeenCalledWith('blob:preview'));
    fireEvent.keyDown(screen.getByRole('dialog'), { key: 'Escape' });
    fireEvent.click(screen.getByRole('button', { name: 'Download licence.PDF' }));
    await waitFor(() => expect(mocks.save).toHaveBeenCalledWith(bytes, 'licence.PDF'));
    expect(load).toHaveBeenCalledTimes(2);
  });

  it('text and CSV: Preview shows the content as text', async () => {
    render(<FileReviewActions file={{ name: 'ledger.csv' }} load={async () => new Blob(['a,b\n1,2'])} />);
    fireEvent.click(screen.getByRole('button', { name: 'Preview ledger.csv' }));
    expect((await screen.findByTestId('file-text-preview')).textContent).toBe('a,b\n1,2');
  });

  it('an older upload titled without an extension follows its stored file', async () => {
    const load = vi.fn().mockResolvedValue(bytes);
    render(<FileReviewActions file={{ name: 'Board resolution', type: null, path: 'apps/1/170-board.DOCX' }} load={load} />);
    expect(screen.queryByRole('button', { name: 'Preview Board resolution' })).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: 'Download Board resolution' }));
    await waitFor(() => expect(mocks.save).toHaveBeenCalledWith(bytes, 'Board resolution.docx'));
  });

  it('a refused file is neither previewed nor saved', async () => {
    render(<FileReviewActions file={{ name: 'licence.pdf' }} load={async () => { throw new Error('Access denied'); }} />);
    fireEvent.click(screen.getByRole('button', { name: 'Preview licence.pdf' }));
    await waitFor(() => expect(mocks.error).toHaveBeenCalledWith('Access denied'));
    fireEvent.click(screen.getByRole('button', { name: 'Download licence.pdf' }));
    await waitFor(() => expect(mocks.error).toHaveBeenCalledTimes(2));
    expect(mocks.save).not.toHaveBeenCalled();
    expect(screen.queryByRole('dialog')).toBeNull();
  });

  it('fetches an address handed over by the screen and saves those bytes', async () => {
    const fetched = new Blob(['from address']);
    const fetchFile = vi.fn().mockResolvedValue({ ok: true, blob: async () => fetched });
    vi.stubGlobal('fetch', fetchFile);
    render(<FileReviewActions file={{ name: 'budget.xlsx' }} load={async () => 'blob:authorized'} />);
    fireEvent.click(screen.getByRole('button', { name: 'Download budget.xlsx' }));
    await waitFor(() => expect(mocks.save).toHaveBeenCalledWith(fetched, 'budget.xlsx'));
    expect(fetchFile).toHaveBeenCalledWith('blob:authorized');
  });
});
