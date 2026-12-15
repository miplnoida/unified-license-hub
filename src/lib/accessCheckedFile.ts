import { supabase } from '@/integrations/supabase/client';

/**
 * Stored files are fetched with the signed-in user's own rights on every request, so the
 * storage access rule is evaluated each time and a revoked permission stops the download at
 * once. No signed link (which would stay usable until it expires) is handed to the browser;
 * callers receive a temporary in-page address for the bytes they were just allowed to read.
 */
const LOCAL_URL_LIFETIME_MS = 5 * 60 * 1000;

const MIME_BY_EXTENSION: Record<string, string> = {
  pdf: 'application/pdf', csv: 'text/csv', json: 'application/json', txt: 'text/plain',
  png: 'image/png', jpg: 'image/jpeg', jpeg: 'image/jpeg', gif: 'image/gif', webp: 'image/webp',
  xlsx: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  docx: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  zip: 'application/zip',
};

export function mimeFromFileName(name: string | null | undefined): string | undefined {
  const ext = (name || '').split('?')[0].split('.').pop()?.toLowerCase();
  return ext ? MIME_BY_EXTENSION[ext] : undefined;
}

/**
 * Types the browser may display from an in-page address. Anything else (HTML, SVG, scripts)
 * is served as a plain download so an uploaded file can never run as part of this site.
 */
const DISPLAYABLE_TYPES = new Set([
  'application/pdf', 'image/png', 'image/jpeg', 'image/gif', 'image/webp', 'text/plain', 'text/csv',
]);

export function temporaryUrlForBlob(source: Blob, lifetimeMs = LOCAL_URL_LIFETIME_MS): string {
  const type = (source.type || '').split(';')[0].trim().toLowerCase();
  const blob = DISPLAYABLE_TYPES.has(type) ? source : new Blob([source], { type: 'application/octet-stream' });
  const url = URL.createObjectURL(blob);
  setTimeout(() => URL.revokeObjectURL(url), lifetimeMs);
  return url;
}

export interface AccessCheckedUrlResult {
  data: { signedUrl: string } | null;
  error: { message: string } | null;
}

/** Same result shape as the storage link call it replaces, so callers stay unchanged. */
export async function accessCheckedFileUrl(bucket: string, path: string): Promise<AccessCheckedUrlResult> {
  if (!bucket || !path) return { data: null, error: { message: 'File not found' } };
  const { data, error } = await supabase.storage.from(bucket).download(path);
  if (error || !data) return { data: null, error: { message: error?.message || 'File not available' } };
  const typed = data.type && data.type !== 'application/octet-stream'
    ? data
    : new Blob([data], { type: mimeFromFileName(path) || 'application/octet-stream' });
  return { data: { signedUrl: temporaryUrlForBlob(typed) }, error: null };
}

/**
 * Asks a backend function for a file. The function re-checks the caller's access and answers
 * with the file itself; a refusal or a missing file comes back as an error message.
 */
export async function accessCheckedFunctionFile(
  functionName: string,
  body: Record<string, unknown>,
  fileName?: string,
): Promise<{ url: string | null; blob: Blob | null; error: string | null; code?: string }> {
  const { data, error } = await supabase.functions.invoke(functionName, { body: { ...body, deliver: 'file' } });
  if (data instanceof Blob) {
    const blob = new Blob([data], { type: mimeFromFileName(fileName) || 'application/octet-stream' });
    return { url: temporaryUrlForBlob(blob), blob, error: null };
  }
  const payload = (data ?? {}) as { error?: string; code?: string };
  return { url: null, blob: null, error: payload.error || error?.message || 'File not available', code: payload.code };
}

/** Saves bytes the caller was just allowed to read as a file on their device. */
export function saveBlobAs(blob: Blob, fileName: string): void {
  // Handed over as a generic file, never as a PDF or image, so the browser saves it
  // instead of showing it in a tab; the file name keeps the real extension.
  const url = URL.createObjectURL(new Blob([blob], { type: 'application/octet-stream' }));
  const a = document.createElement('a');
  a.href = url;
  a.download = fileName;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 30_000);
}
