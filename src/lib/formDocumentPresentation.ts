/** Preview only browser-safe document formats; Office files remain downloadable. */
export function formDocumentKind(file: { name: string; type?: string }): 'pdf' | 'image' | 'download' {
  const extension = file.name.split('.').pop()?.toLowerCase();
  if (extension === 'pdf') return 'pdf';
  if (['png', 'jpg', 'jpeg', 'webp', 'gif'].includes(extension || '')) return 'image';
  // Known non-preview extensions take precedence over misleading saved MIME metadata.
  if (extension && !['bin', file.name.toLowerCase()].includes(extension)) return 'download';
  if (file.type === 'application/pdf') return 'pdf';
  if (['image/png', 'image/jpeg', 'image/webp', 'image/gif'].includes(file.type || '')) return 'image';
  return 'download';
}