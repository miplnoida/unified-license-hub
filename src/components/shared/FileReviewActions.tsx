/* eslint-disable react-refresh/only-export-components -- helpers are kept beside the screen that owns them; this rule concerns live reload while developing only */
import { useEffect, useRef, useState, type ReactNode } from 'react';
import { Download, Eye, Loader2 } from 'lucide-react';
import { toast } from 'sonner';
import { Button } from '@/components/ui/button';
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { PdfDocumentPreview } from '@/components/documents/PdfDocumentPreview';
import { saveBlobAs } from '@/lib/accessCheckedFile';
import {
  canPreviewFile, downloadFileName, fileReviewKind, isOfficeDownloadOnly, OFFICE_DOWNLOAD_HINT,
  previewMimeType, type ReviewableFile,
} from '@/lib/fileReview';
import { cn } from '@/lib/utils';

/**
 * What a screen hands over for one stored file: the bytes it was just allowed to read, or an
 * address for them (an in-page address from `accessCheckedFile`, or a link the server issued).
 * Access is decided by the screen's own loader on every click; nothing is cached here.
 */
export type FileReviewSource = Blob | string | null | undefined;
export type FileReviewLoader = () => Promise<FileReviewSource>;

const TEXT_PREVIEW_LIMIT = 200_000;

async function toBlob(source: FileReviewSource): Promise<Blob | null> {
  if (!source) return null;
  if (typeof source !== 'string') return source;
  const response = await fetch(source);
  if (!response.ok) throw new Error('File not available');
  return response.blob();
}

function readText(blob: Blob): Promise<string> {
  if (typeof blob.text === 'function') return blob.text();
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result ?? ''));
    reader.onerror = () => reject(new Error('This file could not be read.'));
    reader.readAsText(blob);
  });
}

/** Saves the original bytes under the original name; used by every Download entry point. */
export async function downloadReviewedFile(file: ReviewableFile, load: FileReviewLoader): Promise<boolean> {
  const source = await load();
  if (!source) return false;
  const name = downloadFileName(file);
  let blob: Blob | null = null;
  try {
    blob = await toBlob(source);
  } catch (error) {
    // A link on another site that refuses in-page reads: let the browser fetch it directly.
    if (typeof source === 'string' && /^https?:/i.test(source)) {
      const a = document.createElement('a');
      a.href = source;
      a.download = name;
      a.rel = 'noopener noreferrer';
      document.body.appendChild(a);
      a.click();
      a.remove();
      return true;
    }
    throw error;
  }
  if (!blob) return false;
  saveBlobAs(blob, name);
  return true;
}

interface PreviewState { url: string; blob: Blob; text?: string; truncated?: boolean }

type Part = 'name' | 'hint' | 'actions';
type FileAction = 'name' | 'preview' | 'download';

export interface FileReviewActionsProps {
  file: ReviewableFile;
  load: FileReviewLoader;
  /** Which pieces to render; default all three. */
  parts?: Part[];
  disabled?: boolean;
  /** Extra class for the file-name link. */
  nameClassName?: string;
  /** Extra class for the icon buttons. */
  buttonClassName?: string;
  iconClassName?: string;
  className?: string;
  /** Shown instead of the file name inside the link (for example a thumbnail). */
  children?: ReactNode;
  unavailableMessage?: string;
}

/**
 * Filename link, Preview and Download for one uploaded file, following `fileReview.ts`:
 * Word and Excel offer Download only (the name downloads, with a note); every other accepted
 * type offers Preview (the name opens it) and Download.
 */
export function FileReviewActions({
  file, load, parts = ['name', 'hint', 'actions'], disabled = false, nameClassName, buttonClassName,
  iconClassName = 'h-3.5 w-3.5', className, children, unavailableMessage = 'This file is not available.',
}: FileReviewActionsProps) {
  const [busy, setBusy] = useState<Partial<Record<FileAction, boolean>>>({});
  const pendingActions = useRef(new Set<FileAction>());
  const [preview, setPreview] = useState<PreviewState | null>(null);
  const office = isOfficeDownloadOnly(file);
  const previewable = canPreviewFile(file);
  const kind = fileReviewKind(file);
  const label = (file.name || '').trim() || 'file';

  useEffect(() => () => { if (preview) URL.revokeObjectURL(preview.url); }, [preview]);

  const beginAction = (action: FileAction) => {
    if (disabled || pendingActions.current.has(action)) return false;
    pendingActions.current.add(action);
    setBusy(current => ({ ...current, [action]: true }));
    return true;
  };
  const finishAction = (action: FileAction) => {
    pendingActions.current.delete(action);
    setBusy(current => ({ ...current, [action]: false }));
  };

  const download = async (action: FileAction = 'download') => {
    if (!beginAction(action)) return;
    try {
      const ok = await downloadReviewedFile(file, load);
      if (!ok) toast.error(unavailableMessage);
    } catch (error) {
      toast.error((error as Error)?.message || unavailableMessage);
    } finally {
      finishAction(action);
    }
  };

  const openPreview = async (action: FileAction = 'preview') => {
    if (!previewable) { await download(action); return; }
    if (!beginAction(action)) return;
    try {
      const blob = await toBlob(await load());
      if (!blob) { toast.error(unavailableMessage); return; }
      const typed = new Blob([blob], { type: previewMimeType(file) || 'application/octet-stream' });
      const next: PreviewState = { url: URL.createObjectURL(typed), blob };
      if (kind === 'text') {
        const text = await readText(typed);
        next.text = text.slice(0, TEXT_PREVIEW_LIMIT);
        next.truncated = text.length > TEXT_PREVIEW_LIMIT;
      }
      setPreview(next);
    } catch (error) {
      toast.error((error as Error)?.message || unavailableMessage);
    } finally {
      finishAction(action);
    }
  };

  const showName = parts.includes('name');
  const showHint = parts.includes('hint') && office;
  const showActions = parts.includes('actions');

  const nameLink = showName && (
    <button
      type="button"
      disabled={disabled || !!busy.name}
      aria-busy={!!busy.name}
      onClick={() => previewable ? openPreview('name') : download('name')}
      title={previewable ? `Preview ${label}` : `Download ${label}`}
      aria-label={`${previewable ? 'Open preview of' : 'Download file'} ${label}`}
      className={cn(
        'max-w-full truncate text-left text-sm font-medium text-primary underline-offset-2 hover:underline disabled:opacity-60 disabled:no-underline',
        nameClassName,
      )}
    >
      {children ?? label}
    </button>
  );
  const hint = showHint && (
    <p className="text-xs text-muted-foreground" data-testid="office-download-hint">{OFFICE_DOWNLOAD_HINT}</p>
  );
  const actions = showActions && (
    <span className="inline-flex items-center gap-1 shrink-0">
      {previewable && (
        <Button
          type="button" variant="ghost" size="icon" className={cn('h-7 w-7', buttonClassName)}
          disabled={disabled || !!busy.preview} onClick={() => openPreview()}
          aria-busy={!!busy.preview}
          aria-label={`Preview ${label}`} title="Preview"
        >
          {busy.preview ? <Loader2 className={cn(iconClassName, 'animate-spin')} /> : <Eye className={iconClassName} />}
        </Button>
      )}
      <Button
        type="button" variant="ghost" size="icon" className={cn('h-7 w-7', buttonClassName)}
        disabled={disabled || !!busy.download} onClick={() => download()}
        aria-busy={!!busy.download}
        aria-label={`Download ${label}`} title={office ? OFFICE_DOWNLOAD_HINT : 'Download'}
      >
        {busy.download ? <Loader2 className={cn(iconClassName, 'animate-spin')} /> : <Download className={iconClassName} />}
      </Button>
    </span>
  );

  const dialog = (
    <Dialog open={!!preview} onOpenChange={(open) => { if (!open) setPreview(null); }}>
      <DialogContent className="max-w-[95vw] sm:max-w-3xl max-h-[85vh]">
        <DialogHeader>
          <DialogTitle className="break-all pr-6">{label}</DialogTitle>
          <DialogDescription className="sr-only">File preview and download</DialogDescription>
        </DialogHeader>
        <div className="overflow-auto max-h-[65vh]">
          {preview && kind === 'image' && (
            <img src={preview.url} alt={label} className="w-full rounded-lg object-contain max-h-[65vh]" />
          )}
          {preview && kind === 'pdf' && <PdfDocumentPreview url={preview.url} />}
          {preview && kind === 'text' && (
            <>
              <pre className="whitespace-pre-wrap break-words rounded-lg border bg-muted/30 p-3 text-xs font-mono" data-testid="file-text-preview">{preview.text}</pre>
              {preview.truncated && <p className="mt-2 text-xs text-muted-foreground">Only the beginning is shown. Download the file to read all of it.</p>}
            </>
          )}
        </div>
        {preview && (
          <Button type="button" className="justify-self-end" onClick={() => saveBlobAs(preview.blob, downloadFileName(file))}>
            <Download className="h-4 w-4 mr-2" /> Download file
          </Button>
        )}
      </DialogContent>
    </Dialog>
  );

  if (showName && !showActions) {
    return <div className={cn('min-w-0', className)}>{nameLink}{hint}{dialog}</div>;
  }
  if (!showName) {
    return <>{hint}{actions}{dialog}</>;
  }
  return (
    <div className={cn('flex items-center gap-2 min-w-0', className)}>
      <div className="min-w-0 flex-1">{nameLink}{hint}</div>
      {actions}
      {dialog}
    </div>
  );
}
