/**
 * The one file-review rule for every uploaded file shown in OLRAS.
 *
 *  - Microsoft Word and Excel files: download only (no preview action).
 *  - Every other accepted type (PDF, images, plain text, CSV): preview and download.
 *  - Anything a browser could run or cannot show (HTML, SVG, archives, unknown): download only,
 *    so an uploaded file is never rendered as part of this site.
 *
 * The file name's extension decides first (case-insensitive) because saved type metadata is
 * missing or generic on older uploads; the storage path and then the saved type are fallbacks.
 */
export type FileReviewKind = 'office' | 'pdf' | 'image' | 'text' | 'other';

export interface ReviewableFile {
  name?: string | null;
  type?: string | null;
  /** Storage path, used when the display name carries no extension (older uploads). */
  path?: string | null;
}

export const OFFICE_DOWNLOAD_HINT = 'Download to review this file.';

const WORD_EXTENSIONS = ['doc', 'docx', 'docm', 'dot', 'dotx', 'dotm'];
const EXCEL_EXTENSIONS = ['xls', 'xlsx', 'xlsm', 'xlsb', 'xlt', 'xltx', 'xltm'];
const OFFICE_EXTENSIONS = new Set([...WORD_EXTENSIONS, ...EXCEL_EXTENSIONS]);
const IMAGE_EXTENSIONS = new Set(['png', 'jpg', 'jpeg', 'webp', 'gif']);
const TEXT_EXTENSIONS = new Set(['txt', 'csv']);
/** Suffixes that say nothing about the content; the next source is consulted instead. */
const UNINFORMATIVE_EXTENSIONS = new Set(['bin', 'tmp', 'dat', 'upload', 'file']);

const OFFICE_TYPE_PATTERNS = [
  'application/msword',
  'application/vnd.ms-word',
  'application/vnd.ms-excel',
  'application/vnd.openxmlformats-officedocument.wordprocessingml',
  'application/vnd.openxmlformats-officedocument.spreadsheetml',
];
const IMAGE_TYPES = new Set(['image/png', 'image/jpeg', 'image/jpg', 'image/pjpeg', 'image/x-png', 'image/webp', 'image/gif']);
const TEXT_TYPES = new Set(['text/plain', 'text/csv']);

const MIME_BY_KIND_EXTENSION: Record<string, string> = {
  pdf: 'application/pdf', png: 'image/png', jpg: 'image/jpeg', jpeg: 'image/jpeg',
  webp: 'image/webp', gif: 'image/gif', txt: 'text/plain', csv: 'text/csv',
};

/** Lower-case extension of a file name or storage path, without query string; '' when none. */
export function fileExtension(value: string | null | undefined): string {
  const clean = (value || '').trim().split(/[?#]/)[0];
  const last = clean.split(/[\\/]/).pop() || '';
  const dot = last.lastIndexOf('.');
  if (dot <= 0 || dot === last.length - 1) return '';
  const ext = last.slice(dot + 1).trim().toLowerCase();
  return /^[a-z0-9]{1,8}$/.test(ext) ? ext : '';
}

function kindFromExtension(ext: string): FileReviewKind | null {
  if (!ext || UNINFORMATIVE_EXTENSIONS.has(ext)) return null;
  if (OFFICE_EXTENSIONS.has(ext)) return 'office';
  if (ext === 'pdf') return 'pdf';
  if (IMAGE_EXTENSIONS.has(ext)) return 'image';
  if (TEXT_EXTENSIONS.has(ext)) return 'text';
  return 'other';
}

function kindFromType(rawType: string | null | undefined): FileReviewKind | null {
  const type = (rawType || '').split(';')[0].trim().toLowerCase();
  if (!type || type === 'application/octet-stream' || type === 'binary/octet-stream') return null;
  if (OFFICE_TYPE_PATTERNS.some(p => type.startsWith(p))) return 'office';
  if (type === 'application/pdf' || type === 'application/x-pdf') return 'pdf';
  if (IMAGE_TYPES.has(type)) return 'image';
  if (TEXT_TYPES.has(type)) return 'text';
  return 'other';
}

export function fileReviewKind(file: ReviewableFile): FileReviewKind {
  return kindFromExtension(fileExtension(file.name))
    ?? kindFromExtension(fileExtension(file.path))
    ?? kindFromType(file.type)
    ?? 'other';
}

/** Word and Excel: download only, with the "Download to review this file." note. */
export function isOfficeDownloadOnly(file: ReviewableFile): boolean {
  return fileReviewKind(file) === 'office';
}

export function canPreviewFile(file: ReviewableFile): boolean {
  const kind = fileReviewKind(file);
  return kind === 'pdf' || kind === 'image' || kind === 'text';
}

/** Type used to display previewable bytes; never taken from the upload's own claim. */
export function previewMimeType(file: ReviewableFile): string | undefined {
  if (!canPreviewFile(file)) return undefined;
  const ext = [fileExtension(file.name), fileExtension(file.path)].find(e => MIME_BY_KIND_EXTENSION[e]);
  if (ext) return MIME_BY_KIND_EXTENSION[ext];
  const kind = fileReviewKind(file);
  if (kind === 'pdf') return 'application/pdf';
  const type = (file.type || '').split(';')[0].trim().toLowerCase();
  return type || undefined;
}

/**
 * Name the saved copy gets: the original name, with the stored extension restored when an older
 * record kept only a title.
 */
export function downloadFileName(file: ReviewableFile): string {
  const name = (file.name || '').trim().replace(/[\\/]/g, '_');
  const pathName = (file.path || '').split(/[?#]/)[0].split(/[\\/]/).pop() || '';
  if (!name) return pathName || 'download';
  if (fileExtension(name)) return name;
  const ext = fileExtension(file.path);
  return ext && !UNINFORMATIVE_EXTENSIONS.has(ext) ? `${name}.${ext}` : name;
}
