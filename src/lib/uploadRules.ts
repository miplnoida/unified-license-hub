/**
 * The one upload format rule for every file field in the application.
 *
 *   image    → .png .jpg .jpeg
 *   document → .doc .docx .xls .xlsx .pdf
 *   any      → both lists (used when a field does not say what it expects)
 *
 * A file is accepted only when its extension is in the field's list, the type
 * the browser reports agrees with that extension, and the file's first bytes
 * are what that extension claims (so a renamed file is refused).
 * File size limits are not decided here and stay with each screen.
 */
import { useSyncExternalStore } from 'react';

export type UploadKind = 'image' | 'document' | 'any';

export const IMAGE_UPLOAD_EXTENSIONS = ['.png', '.jpg', '.jpeg'] as const;
export const DOCUMENT_UPLOAD_EXTENSIONS = ['.doc', '.docx', '.xls', '.xlsx', '.pdf'] as const;
export const ALL_UPLOAD_EXTENSIONS = [...IMAGE_UPLOAD_EXTENSIONS, ...DOCUMENT_UPLOAD_EXTENSIONS] as const;

const MIME_BY_EXTENSION: Record<string, string[]> = {
  '.png': ['image/png', 'image/x-png'],
  '.jpg': ['image/jpeg', 'image/jpg', 'image/pjpeg'],
  '.jpeg': ['image/jpeg', 'image/jpg', 'image/pjpeg'],
  '.pdf': ['application/pdf', 'application/x-pdf'],
  '.doc': ['application/msword'],
  '.docx': ['application/vnd.openxmlformats-officedocument.wordprocessingml.document'],
  '.xls': ['application/vnd.ms-excel'],
  '.xlsx': ['application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'],
};
/** Browsers without the matching program installed report no type at all. */
const UNKNOWN_MIME = ['', 'application/octet-stream'];

export const UPLOAD_FORMAT_MESSAGES: Record<UploadKind, string> = {
  image: 'Invalid file format. Please upload a PNG, JPG or JPEG image.',
  document: 'Invalid file format. Please upload a DOC, DOCX, XLS, XLSX or PDF document.',
  any: 'Invalid file format. Please upload a PNG, JPG, JPEG, DOC, DOCX, XLS, XLSX or PDF file.',
};

/** True for the three format messages, which screens show below the field instead of as a pop-up. */
export function isUploadFormatMessage(message: string | null | undefined): boolean {
  return !!message && Object.values(UPLOAD_FORMAT_MESSAGES).includes(message);
}

export function uploadExtension(fileName: string | null | undefined): string {
  const name = (fileName ?? '').trim();
  const dot = name.lastIndexOf('.');
  return dot > 0 ? name.slice(dot).toLowerCase() : '';
}

export function uploadExtensions(kind: UploadKind = 'any'): string[] {
  if (kind === 'image') return [...IMAGE_UPLOAD_EXTENSIONS];
  if (kind === 'document') return [...DOCUMENT_UPLOAD_EXTENSIONS];
  return [...ALL_UPLOAD_EXTENSIONS];
}

/** Turns a field's configured list (extensions, bare names or MIME types) into permitted extensions. */
function configuredExtensions(configured: readonly string[] | null | undefined): string[] {
  const found = new Set<string>();
  for (const entry of configured ?? []) {
    for (const raw of String(entry ?? '').split(',')) {
      const value = raw.trim().toLowerCase();
      if (!value) continue;
      if (value === 'image/*') { IMAGE_UPLOAD_EXTENSIONS.forEach(e => found.add(e)); continue; }
      if (value.includes('/')) {
        for (const [ext, mimes] of Object.entries(MIME_BY_EXTENSION)) if (mimes.includes(value)) found.add(ext);
        continue;
      }
      const ext = value.startsWith('.') ? value : `.${value}`;
      if ((ALL_UPLOAD_EXTENSIONS as readonly string[]).includes(ext)) found.add(ext);
    }
  }
  // JPG and JPEG are one format: a field that lists either accepts both spellings.
  if (found.has('.jpg') || found.has('.jpeg')) { found.add('.jpg'); found.add('.jpeg'); }
  return (ALL_UPLOAD_EXTENSIONS as readonly string[]).filter(ext => found.has(ext));
}

export interface UploadRule { kind: UploadKind; extensions: string[] }

/**
 * The rule for one field. `configured` is what the form designer ticked for
 * the field (may be empty, and may list formats that are no longer accepted):
 * only formats on the application-wide list survive, and a field left with
 * nothing falls back to the whole list for its kind.
 */
export function uploadRule(kind?: UploadKind | null, configured?: readonly string[] | null): UploadRule {
  const chosen = configuredExtensions(configured);
  const images = IMAGE_UPLOAD_EXTENSIONS as readonly string[];
  const derived: UploadKind = !chosen.length ? 'any'
    : chosen.every(e => images.includes(e)) ? 'image'
    : chosen.some(e => images.includes(e)) ? 'any' : 'document';
  const finalKind = kind ?? derived;
  const base = uploadExtensions(finalKind);
  const extensions = chosen.filter(e => base.includes(e));
  return { kind: finalKind, extensions: extensions.length ? extensions : base };
}

function asRule(rule?: UploadKind | UploadRule | null): UploadRule {
  if (!rule) return uploadRule('any');
  return typeof rule === 'string' ? uploadRule(rule) : rule;
}

/** Value for a file input's `accept`, so the picker offers only permitted files. */
export function uploadAccept(rule?: UploadKind | UploadRule | null): string {
  const { extensions } = asRule(rule);
  const mimes = new Set<string>();
  extensions.forEach(ext => mimes.add(MIME_BY_EXTENSION[ext][0]));
  return [...extensions, ...mimes].join(',');
}

/** "PNG, JPG, JPEG" */
export function uploadFormatList(rule?: UploadKind | UploadRule | null): string {
  return asRule(rule).extensions.map(ext => ext.slice(1).toUpperCase()).join(', ');
}

export function uploadFormatHint(rule?: UploadKind | UploadRule | null): string {
  return `Allowed formats: ${uploadFormatList(rule)}`;
}

/** Largest file the shared upload transports accept, in MB. */
export const DEFAULT_UPLOAD_MAX_MB = 20;

/** A form field's own limit when the designer set one, never above the transport limit. */
export function uploadMaxSizeMB(configured?: number | null): number {
  const own = Number(configured);
  return Number.isFinite(own) && own > 0 ? Math.min(own, DEFAULT_UPLOAD_MAX_MB) : DEFAULT_UPLOAD_MAX_MB;
}

/** "Maximum file size: 20 MB" (or KB below 1 MB); '' when the screen gives no limit. */
export function uploadSizeHint(maxSizeMB?: number | null): string {
  const mb = Number(maxSizeMB);
  if (!Number.isFinite(mb) || mb <= 0) return '';
  const text = mb < 1 ? `${Math.round(mb * 1024)} KB` : `${Number(mb.toFixed(2))} MB`;
  return `Maximum file size: ${text}`;
}

export function uploadFormatMessage(rule?: UploadKind | UploadRule | null): string {
  return UPLOAD_FORMAT_MESSAGES[asRule(rule).kind];
}

/** Extension and reported type. Returns the message to show, or null when the file may proceed. */
export function uploadFormatError(file: { name: string; type?: string }, rule?: UploadKind | UploadRule | null): string | null {
  const resolved = asRule(rule);
  const ext = uploadExtension(file.name);
  if (!ext || !resolved.extensions.includes(ext)) return uploadFormatMessage(resolved);
  const mime = (file.type ?? '').trim().toLowerCase();
  if (!UNKNOWN_MIME.includes(mime) && !MIME_BY_EXTENSION[ext].includes(mime)) return uploadFormatMessage(resolved);
  return null;
}

function readBytes(blob: Blob): Promise<Uint8Array> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(new Uint8Array(reader.result as ArrayBuffer));
    reader.onerror = () => reject(reader.error ?? new Error('The file could not be read.'));
    reader.readAsArrayBuffer(blob);
  });
}

function startsWith(bytes: Uint8Array, signature: number[]): boolean {
  return bytes.length >= signature.length && signature.every((value, index) => bytes[index] === value);
}

function contains(bytes: Uint8Array, text: string): boolean {
  const needle = Array.from(text, ch => ch.charCodeAt(0));
  outer: for (let i = 0; i <= bytes.length - needle.length; i++) {
    for (let j = 0; j < needle.length; j++) if (bytes[i + j] !== needle[j]) continue outer;
    return true;
  }
  return false;
}

const OLE = [0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1];
const ZIP = [0x50, 0x4b, 0x03, 0x04];
const HEAD_BYTES = 64 * 1024;
const TAIL_BYTES = 512 * 1024;

/** True when the file's bytes are what its extension claims. */
export async function uploadContentMatches(file: File): Promise<boolean> {
  const ext = uploadExtension(file.name);
  let head: Uint8Array;
  try { head = await readBytes(file.slice(0, HEAD_BYTES)); } catch { return false; }
  switch (ext) {
    case '.png': return startsWith(head, [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
    case '.jpg':
    case '.jpeg': return startsWith(head, [0xff, 0xd8, 0xff]);
    case '.pdf': return contains(head.subarray(0, 1024), '%PDF-');
    case '.doc':
    case '.xls': return startsWith(head, OLE);
    case '.docx':
    case '.xlsx': {
      if (!startsWith(head, ZIP)) return false;
      const folder = ext === '.docx' ? 'word/' : 'xl/';
      if (contains(head, folder)) return true;
      if (file.size <= HEAD_BYTES) return false;
      // The list of everything inside the package sits at the end of the file.
      try { return contains(await readBytes(file.slice(Math.max(HEAD_BYTES - 16, file.size - TAIL_BYTES))), folder); }
      catch { return false; }
    }
    default: return false;
  }
}

/** Format first, then content. Returns the message to show, or null. */
export async function uploadFileError(file: File, rule?: UploadKind | UploadRule | null): Promise<string | null> {
  const format = uploadFormatError(file, rule);
  if (format) return format;
  return (await uploadContentMatches(file)) ? null : uploadFormatMessage(rule);
}

/* ── Inline messages ───────────────────────────────────────────────────────
 * Each upload field has a key; the screen renders <UploadRuleNote field="key">
 * below the field and the check reports there. A file remembers the field it
 * was chosen in, so a later refusal (content check at upload time) lands under
 * the same field. */
const errors = new Map<string, string>();
const listeners = new Set<() => void>();
const fileField = new WeakMap<File, { field: string; rule: UploadRule }>();

export function reportUploadError(field: string | null | undefined, message: string | null): void {
  if (!field) return;
  if (message) errors.set(field, message); else if (errors.has(field)) errors.delete(field); else return;
  listeners.forEach(listener => listener());
}

export function useUploadError(field: string | null | undefined): string | null {
  return useSyncExternalStore(
    listener => { listeners.add(listener); return () => { listeners.delete(listener); }; },
    () => (field ? errors.get(field) ?? null : null),
    () => null,
  );
}

export function rememberUploadField(file: File, field: string | null | undefined, rule?: UploadKind | UploadRule | null): void {
  if (field) fileField.set(file, { field, rule: asRule(rule) });
}

/** Content check used by the upload transports just before bytes are sent. */
export async function uploadContentError(file: File): Promise<string | null> {
  const known = fileField.get(file);
  const rule = known?.rule ?? uploadRule('any');
  const message = await uploadFileError(file, rule);
  if (message) reportUploadError(known?.field, message);
  return message;
}

/**
 * Checks chosen or dropped files for one field: returns the files that may
 * proceed and shows the field's message when any was refused (cleared when
 * all pass). Read the FileList into this call before resetting the input.
 */
export async function acceptUploadFiles(
  files: FileList | readonly File[] | null | undefined,
  rule: UploadKind | UploadRule | null | undefined,
  field: string,
): Promise<File[]> {
  const chosen = Array.from(files ?? []);
  const resolved = asRule(rule);
  const accepted: File[] = [];
  let message: string | null = null;
  for (const file of chosen) {
    const problem = await uploadFileError(file, resolved);
    if (problem) message = problem; else { rememberUploadField(file, field, resolved); accepted.push(file); }
  }
  if (chosen.length) reportUploadError(field, message);
  return accepted;
}

/**
 * For a visible file picker that shows the chosen names itself: when any
 * chosen file is refused the whole choice is cleared (so the picker never
 * shows a file that will not be sent) and nothing is returned.
 */
export async function acceptPickerFiles(
  input: HTMLInputElement,
  rule: UploadKind | UploadRule | null | undefined,
  field: string,
): Promise<File[]> {
  const chosen = Array.from(input.files ?? []);
  const accepted = await acceptUploadFiles(chosen, rule, field);
  if (accepted.length !== chosen.length) { input.value = ''; return []; }
  return accepted;
}
