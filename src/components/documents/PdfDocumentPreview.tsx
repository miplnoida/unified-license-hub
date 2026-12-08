import { useEffect, useRef, useState } from 'react';
import type { PDFDocumentProxy } from 'pdfjs-dist';
import workerUrl from 'pdfjs-dist/build/pdf.worker.min.mjs?url';
import { ChevronLeft, ChevronRight, Loader2 } from 'lucide-react';
import { Button } from '@/components/ui/button';

/** Renders already-authorized PDF bytes, without a browser PDF plugin or iframe. */
export function PdfDocumentPreview({ url }: { url: string }) {
  const [pdf, setPdf] = useState<PDFDocumentProxy | null>(null);
  const [pageNumber, setPageNumber] = useState(1);
  const [error, setError] = useState('');
  const [rendering, setRendering] = useState(true);
  const [width, setWidth] = useState(640);
  const container = useRef<HTMLDivElement>(null);
  const canvas = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    const element = container.current;
    if (!element) return;
    let timer: ReturnType<typeof setTimeout> | undefined;
    const update = () => {
      const nextWidth = Math.max(1, Math.floor(element.clientWidth || 640));
      setWidth(current => current === nextWidth ? current : nextWidth);
    };
    update();
    if (typeof ResizeObserver === 'undefined') return;
    const observer = new ResizeObserver(() => {
      clearTimeout(timer);
      timer = setTimeout(update, 120);
    });
    observer.observe(element);
    return () => { clearTimeout(timer); observer.disconnect(); };
  }, []);

  useEffect(() => {
    let disposed = false;
    let task: ReturnType<typeof import('pdfjs-dist')['getDocument']> | undefined;
    const controller = new AbortController();
    setPdf(null);
    setError('');
    setPageNumber(1);
    setRendering(true);
    const load = async () => {
      try {
        const pdfjs = await import('pdfjs-dist');
        if (disposed) return;
        pdfjs.GlobalWorkerOptions.workerSrc = workerUrl;
        const response = await fetch(url, { signal: controller.signal });
        if (!response.ok) throw new Error('PDF could not be loaded');
        const bytes = new Uint8Array(await response.arrayBuffer());
        if (disposed) return;
        task = pdfjs.getDocument({ data: bytes, isEvalSupported: false });
        const document = await task.promise;
        if (!disposed) setPdf(document);
      } catch {
        if (!disposed) {
          setError('Unable to preview this PDF. Use Download file to open it on your device.');
          setRendering(false);
        }
      }
    };
    void load();
    return () => {
      disposed = true;
      controller.abort();
      void task?.destroy();
    };
  }, [url]);

  useEffect(() => {
    if (!pdf) return;
    let disposed = false;
    let task: ReturnType<Awaited<ReturnType<PDFDocumentProxy['getPage']>>['render']> | undefined;
    setRendering(true);
    setError('');
    const render = async () => {
      try {
        const page = await pdf.getPage(pageNumber);
        const element = canvas.current;
        if (disposed || !element) return;
        // Render privately; resizing the visible canvas clears the page immediately.
        // Each task owns its canvas, including when cancellation settles asynchronously.
        const buffer = document.createElement('canvas');
        const context = buffer.getContext('2d');
        if (!context) throw new Error('Canvas unavailable');
        const base = page.getViewport({ scale: 1 });
        const viewport = page.getViewport({ scale: (width / base.width) * Math.min(window.devicePixelRatio || 1, 2) });
        buffer.width = Math.ceil(viewport.width);
        buffer.height = Math.ceil(viewport.height);
        task = page.render({ canvasContext: context, viewport });
        await task.promise;
        if (disposed) return;
        const visibleContext = element.getContext('2d');
        if (!visibleContext) throw new Error('Canvas unavailable');
        element.width = buffer.width;
        element.height = buffer.height;
        visibleContext.drawImage(buffer, 0, 0);
        setRendering(false);
      } catch {
        if (!disposed) {
          setError('Unable to preview this PDF. Use Download file to open it on your device.');
          setRendering(false);
        }
      }
    };
    void render();
    return () => { disposed = true; task?.cancel(); };
  }, [pdf, pageNumber, width]);

  return (
    <div role="region" aria-label="PDF preview" className="min-w-0 space-y-2">
      {pdf && !error && (
        <div className="flex items-center justify-center gap-3">
          <Button type="button" variant="outline" size="icon" title="Previous PDF page" aria-label="Previous PDF page" disabled={pageNumber === 1 || rendering} onClick={() => setPageNumber(number => number - 1)}><ChevronLeft className="h-4 w-4" /></Button>
          <span className="text-sm tabular-nums" aria-live="polite">Page {pageNumber} of {pdf.numPages}</span>
          <Button type="button" variant="outline" size="icon" title="Next PDF page" aria-label="Next PDF page" disabled={pageNumber === pdf.numPages || rendering} onClick={() => setPageNumber(number => number + 1)}><ChevronRight className="h-4 w-4" /></Button>
        </div>
      )}
      {error ? <p role="alert" className="py-6 text-center text-sm text-destructive">{error}</p> : (
        <div className="relative h-[55vh] overflow-auto border rounded-md [scrollbar-gutter:stable]" aria-busy={rendering}>
          <div ref={container} className="w-full min-w-0">
            <canvas ref={canvas} className="block w-full" aria-label={`PDF page ${pageNumber}`} />
          </div>
          {rendering && <p role="status" className="absolute inset-x-0 top-0 flex items-center justify-center gap-2 bg-background/90 py-2 text-sm text-muted-foreground"><Loader2 className="h-4 w-4 animate-spin motion-reduce:animate-none" /> Loading PDF…</p>}
        </div>
      )}
    </div>
  );
}