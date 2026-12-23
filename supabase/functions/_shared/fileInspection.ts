// Built-in content check for uploaded files (owner decision 2026-12-23).
// It confirms a file is the type it claims and holds no program, macro or script.
// It is NOT an antivirus engine and must never be described as one.
// Pure TypeScript (no Deno or Node APIs) so the same code runs in the worker and in tests.

export type InspectionVerdict = 'clean' | 'suspicious' | 'infected' | 'scan_error';
export interface InspectionResult { verdict: InspectionVerdict; detail: string }

export const BUILT_IN_PROVIDER = 'built-in-content-check';

const EICAR = 'X5O!P%@AP[4\\PZX54(P^)7CC)7}$EICAR-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*';

type Kind = 'pdf' | 'png' | 'jpeg' | 'webp' | 'ooxml_word' | 'ooxml_excel' | 'ole' | 'text';

const KIND_BY_MIME: Record<string, Kind> = {
  'application/pdf': 'pdf',
  'image/png': 'png',
  'image/jpeg': 'jpeg',
  'image/jpg': 'jpeg',
  'image/webp': 'webp',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document': 'ooxml_word',
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet': 'ooxml_excel',
  'application/msword': 'ole',
  'application/vnd.ms-excel': 'ole',
  'text/plain': 'text',
  'text/csv': 'text',
  'application/json': 'text',
  'application/xml': 'text',
  'text/xml': 'text',
};

const KIND_BY_EXTENSION: Record<string, Kind> = {
  pdf: 'pdf', png: 'png', jpg: 'jpeg', jpeg: 'jpeg', webp: 'webp',
  docx: 'ooxml_word', xlsx: 'ooxml_excel', doc: 'ole', xls: 'ole', txt: 'text', csv: 'text', json: 'text', xml: 'text',
};

function startsWith(bytes: Uint8Array, sig: number[], offset = 0): boolean {
  if (bytes.length < offset + sig.length) return false;
  for (let i = 0; i < sig.length; i++) if (bytes[offset + i] !== sig[i]) return false;
  return true;
}

const latin1 = new TextDecoder('latin1');
const textCache = new WeakMap<Uint8Array, { plain: string; lower?: string }>();

/** One-byte-per-character view of the file, so searches use the fast native string search. */
function asText(bytes: Uint8Array): { plain: string; lower?: string } {
  let entry = textCache.get(bytes);
  if (!entry) { entry = { plain: latin1.decode(bytes) }; textCache.set(bytes, entry); }
  return entry;
}

/** Search for an ASCII needle; `wide` searches the UTF-16LE form used inside legacy Office files. */
function contains(bytes: Uint8Array, needle: string, opts: { wide?: boolean; ignoreCase?: boolean } = {}): boolean {
  const entry = asText(bytes);
  let target = needle;
  if (opts.wide) target = needle.split('').map((c) => c + '\u0000').join('');
  if (opts.ignoreCase) {
    entry.lower ??= entry.plain.toLowerCase();
    return entry.lower.includes(target.toLowerCase());
  }
  return entry.plain.includes(target);
}

/** File names listed in a ZIP central directory; null when the archive cannot be read. */
export function zipEntryNames(bytes: Uint8Array): string[] | null {
  const min = Math.max(0, bytes.length - 65557);
  let eocd = -1;
  for (let i = bytes.length - 22; i >= min; i--) {
    if (bytes[i] === 0x50 && bytes[i + 1] === 0x4b && bytes[i + 2] === 0x05 && bytes[i + 3] === 0x06) { eocd = i; break; }
  }
  if (eocd < 0) return null;
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const count = view.getUint16(eocd + 10, true);
  let pos = view.getUint32(eocd + 16, true);
  const names: string[] = [];
  const decoder = new TextDecoder();
  for (let i = 0; i < count; i++) {
    if (pos + 46 > bytes.length || view.getUint32(pos, true) !== 0x02014b50) return null;
    const nameLen = view.getUint16(pos + 28, true);
    const extraLen = view.getUint16(pos + 30, true);
    const commentLen = view.getUint16(pos + 32, true);
    if (pos + 46 + nameLen > bytes.length) return null;
    names.push(decoder.decode(bytes.subarray(pos + 46, pos + 46 + nameLen)));
    pos += 46 + nameLen + extraLen + commentLen;
  }
  return names;
}

function isProgram(bytes: Uint8Array): string | null {
  if (startsWith(bytes, [0x4d, 0x5a])) return 'Windows program';
  if (startsWith(bytes, [0x7f, 0x45, 0x4c, 0x46])) return 'Linux program';
  if (startsWith(bytes, [0xcf, 0xfa, 0xed, 0xfe]) || startsWith(bytes, [0xfe, 0xed, 0xfa, 0xcf])
      || startsWith(bytes, [0xca, 0xfe, 0xba, 0xbe])) return 'program';
  if (startsWith(bytes, [0x23, 0x21])) return 'script';
  return null;
}

const PROGRAM_ENTRY = /\.(exe|dll|scr|com|bat|cmd|ps1|vbs|vbe|js|jse|wsf|hta|jar|msi|lnk|sh)$/i;

function inspectOoxml(bytes: Uint8Array, kind: 'ooxml_word' | 'ooxml_excel'): InspectionResult {
  const names = zipEntryNames(bytes);
  if (!names) return { verdict: 'suspicious', detail: 'The file is not a readable Office document.' };
  const root = kind === 'ooxml_word' ? 'word/' : 'xl/';
  if (!names.includes('[Content_Types].xml') || !names.some((n) => n.startsWith(root))) {
    return { verdict: 'suspicious', detail: 'The content does not match the file type it claims.' };
  }
  if (names.some((n) => /vbaProject\.bin$/i.test(n) || /vbaData\.xml$/i.test(n))) {
    return { verdict: 'suspicious', detail: 'The document contains macros.' };
  }
  if (names.some((n) => /activeX\//i.test(n))) {
    return { verdict: 'suspicious', detail: 'The document contains embedded controls.' };
  }
  if (names.some((n) => PROGRAM_ENTRY.test(n))) {
    return { verdict: 'suspicious', detail: 'The document contains an embedded program or script.' };
  }
  return { verdict: 'clean', detail: 'Type matches content; no macro, program or script found.' };
}

const RISKY_ATTACHMENT = /\.(exe|dll|scr|com|bat|cmd|ps1|vbs|vbe|js|jse|wsf|hta|jar|msi|lnk|sh|html?|docm|xlsm|pptm)$/i;

/** Names of files attached inside a PDF (literal and hex strings of /F and /UF entries). */
export function pdfAttachmentNames(bytes: Uint8Array): string[] {
  const text = asText(bytes).plain;
  const names: string[] = [];
  for (const m of text.matchAll(/\/U?F\s*\(((?:\\.|[^\\)]){1,300})\)/g)) names.push(m[1].replace(/\0/g, ''));
  for (const m of text.matchAll(/\/U?F\s*<([0-9A-Fa-f\s]{2,1200})>/g)) {
    const hex = m[1].replace(/\s/g, '');
    let out = '';
    for (let i = 0; i + 1 < hex.length; i += 2) {
      const code = parseInt(hex.slice(i, i + 2), 16);
      if (code >= 32 && code < 127) out += String.fromCharCode(code);
    }
    if (out) names.push(out);
  }
  return names;
}

function inspectPdf(bytes: Uint8Array): InspectionResult {
  if (!contains(bytes.subarray(0, 1024), '%PDF-')) {
    return { verdict: 'suspicious', detail: 'The content does not match the file type it claims.' };
  }
  for (const marker of ['/JavaScript', '/JS ', '/JS(', '/JS<', '/Launch', '/RichMedia']) {
    if (contains(bytes, marker)) {
      return { verdict: 'suspicious', detail: 'The PDF contains a script or launch action.' };
    }
  }
  if (contains(bytes, '/EmbeddedFile')) {
    // Attachments are common (for example signing or content credentials); only a program,
    // script or macro attachment, or one whose name cannot be read, holds the file back.
    const names = pdfAttachmentNames(bytes);
    if (names.length === 0) return { verdict: 'suspicious', detail: 'The PDF contains an attachment that could not be identified.' };
    if (names.some((n) => RISKY_ATTACHMENT.test(n.trim()))) {
      return { verdict: 'suspicious', detail: 'The PDF contains an attached program, script or macro document.' };
    }
    return { verdict: 'clean', detail: 'Type matches content; no script or launch action; attachments are not programs.' };
  }
  return { verdict: 'clean', detail: 'Type matches content; no script, launch action or attachment found.' };
}

function inspectImage(bytes: Uint8Array, kind: 'png' | 'jpeg' | 'webp'): InspectionResult {
  const ok = kind === 'png' ? startsWith(bytes, [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])
    : kind === 'jpeg' ? startsWith(bytes, [0xff, 0xd8, 0xff])
    : startsWith(bytes, [0x52, 0x49, 0x46, 0x46]) && startsWith(bytes, [0x57, 0x45, 0x42, 0x50], 8);
  if (!ok) return { verdict: 'suspicious', detail: 'The content does not match the file type it claims.' };
  if (contains(bytes, '<script', { ignoreCase: true }) || contains(bytes, '<?php', { ignoreCase: true })) {
    return { verdict: 'suspicious', detail: 'The image contains a script.' };
  }
  return { verdict: 'clean', detail: 'Type matches content; no script found.' };
}

function inspectOle(bytes: Uint8Array): InspectionResult {
  if (!startsWith(bytes, [0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1])) {
    return { verdict: 'suspicious', detail: 'The content does not match the file type it claims.' };
  }
  if (contains(bytes, '_VBA_PROJECT', { wide: true }) || contains(bytes, 'Macros', { wide: true })) {
    return { verdict: 'suspicious', detail: 'The document contains macros.' };
  }
  return { verdict: 'clean', detail: 'Type matches content; no macro found.' };
}

function inspectText(bytes: Uint8Array): InspectionResult {
  if (bytes.includes(0)) return { verdict: 'suspicious', detail: 'The content does not match the file type it claims.' };
  if (contains(bytes, '<script', { ignoreCase: true }) || contains(bytes, '<?php', { ignoreCase: true })) {
    return { verdict: 'suspicious', detail: 'The file contains a script.' };
  }
  return { verdict: 'clean', detail: 'Plain text; no script found.' };
}

/**
 * Inspect a file. `clean` is returned only when the content was positively recognised;
 * anything the check cannot judge is `scan_error`, which leaves the file unreleased.
 */
export function inspectFile(bytes: Uint8Array, mimeType: string | null | undefined, fileName: string | null | undefined): InspectionResult {
  if (!bytes || bytes.length === 0) return { verdict: 'suspicious', detail: 'The file is empty.' };
  if (contains(bytes.subarray(0, 4096), EICAR)) return { verdict: 'infected', detail: 'The file matches the standard antivirus test signature.' };
  const program = isProgram(bytes);
  if (program) return { verdict: 'infected', detail: `The file is a ${program}, not a document.` };

  const mime = (mimeType ?? '').toLowerCase().split(';')[0].trim();
  const ext = (fileName ?? '').toLowerCase().split('.').pop() ?? '';
  const byMime = KIND_BY_MIME[mime];
  const byExt = KIND_BY_EXTENSION[ext];
  if (!byMime) return { verdict: 'scan_error', detail: 'This file type is not covered by the built-in check.' };
  if (byExt && byExt !== byMime) return { verdict: 'suspicious', detail: 'The file name and the file type it claims do not agree.' };

  switch (byMime) {
    case 'pdf': return inspectPdf(bytes);
    case 'png': case 'jpeg': case 'webp': return inspectImage(bytes, byMime);
    case 'ooxml_word': case 'ooxml_excel': return inspectOoxml(bytes, byMime);
    case 'ole': return inspectOle(bytes);
    case 'text': return inspectText(bytes);
  }
}

export async function sha256Hex(bytes: Uint8Array): Promise<string> {
  const hash = await crypto.subtle.digest('SHA-256', bytes as unknown as BufferSource);
  return Array.from(new Uint8Array(hash)).map((b) => b.toString(16).padStart(2, '0')).join('');
}
