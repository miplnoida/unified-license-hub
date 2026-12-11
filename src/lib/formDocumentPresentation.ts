import { fileReviewKind } from '@/lib/fileReview';

/** Kept for existing callers; the rule itself lives in `fileReview.ts`. */
export function formDocumentKind(file: { name: string; type?: string }): 'pdf' | 'image' | 'download' {
  const kind = fileReviewKind(file);
  return kind === 'pdf' || kind === 'image' ? kind : 'download';
}
