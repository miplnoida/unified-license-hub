import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { PdfDocumentPreview } from '@/components/documents/PdfDocumentPreview';

const engine = vi.hoisted(() => ({ load: vi.fn(), page: vi.fn(), render: vi.fn(), destroy: vi.fn(), cancel: vi.fn() }));
vi.mock('pdfjs-dist', () => ({ GlobalWorkerOptions: {}, getDocument: engine.load }));

beforeEach(() => {
  vi.clearAllMocks();
  vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: true, arrayBuffer: async () => new Uint8Array([37, 80, 68, 70]).buffer }));
  vi.spyOn(HTMLCanvasElement.prototype, 'getContext').mockReturnValue({} as CanvasRenderingContext2D);
  engine.render.mockReturnValue({ promise: Promise.resolve(), cancel: engine.cancel });
  engine.page.mockResolvedValue({ getViewport: ({ scale }: { scale: number }) => ({ width: 600 * scale, height: 800 * scale }), render: engine.render });
  engine.load.mockReturnValue({ promise: Promise.resolve({ numPages: 2, getPage: engine.page }), destroy: engine.destroy });
});
afterEach(() => { vi.restoreAllMocks(); vi.unstubAllGlobals(); });

describe('PDF document rendering', () => {
  it('renders authorized bytes with script evaluation disabled and navigates all pages', async () => {
    render(<PdfDocumentPreview url="blob:http://localhost/authorized-pdf" />);
    await waitFor(() => expect(engine.render).toHaveBeenCalledTimes(1));
    expect(fetch).toHaveBeenCalledWith('blob:http://localhost/authorized-pdf', expect.objectContaining({ signal: expect.any(AbortSignal) }));
    expect(engine.load).toHaveBeenCalledWith({ data: new Uint8Array([37, 80, 68, 70]), isEvalSupported: false });
    const next = screen.getByRole('button', { name: 'Next PDF page' });
    await waitFor(() => expect(next).toBeEnabled());
    fireEvent.click(next);
    await waitFor(() => expect(engine.page).toHaveBeenCalledWith(2));
    await waitFor(() => expect(screen.getByRole('button', { name: 'Previous PDF page' })).toBeEnabled());
    fireEvent.click(screen.getByRole('button', { name: 'Previous PDF page' }));
    await waitFor(() => expect(engine.page.mock.calls.map(call => call[0])).toEqual([1, 2, 1]));
  });
  it('does not parse PDF bytes after a failed fetch', async () => {
    vi.mocked(fetch).mockResolvedValue({ ok: false } as Response);
    render(<PdfDocumentPreview url="blob:http://localhost/missing-pdf" />);
    await screen.findByRole('alert');
    expect(engine.load).not.toHaveBeenCalled();
  });
  it('destroys the PDF task on close', async () => {
    const view = render(<PdfDocumentPreview url="blob:http://localhost/authorized-pdf" />);
    await waitFor(() => expect(engine.render).toHaveBeenCalled());
    view.unmount();
    expect(engine.destroy).toHaveBeenCalledTimes(1);
    expect(engine.cancel).toHaveBeenCalled();
  });
});