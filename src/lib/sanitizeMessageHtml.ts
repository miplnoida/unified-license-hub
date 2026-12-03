import DOMPurify from 'dompurify';

// Formatting the correspondence composer can produce. Everything else is
// removed, including every event handler, embedded content and styling.
const ALLOWED_TAGS = ['p', 'br', 'div', 'span', 'b', 'strong', 'i', 'em', 'u', 's', 'ul', 'ol', 'li', 'blockquote', 'a'];
const ALLOWED_ATTR = ['href', 'target', 'rel'];

/** Makes stored message HTML safe to display to another participant. */
export function sanitizeMessageHtml(html: string): string {
  const clean = DOMPurify.sanitize(html ?? '', {
    ALLOWED_TAGS,
    ALLOWED_ATTR,
    ALLOWED_URI_REGEXP: /^(?:https?:|mailto:)/i,
    ALLOW_DATA_ATTR: false,
  });
  // Links always open in a new tab without access to this page.
  return clean.replace(/<a /g, '<a target="_blank" rel="noopener noreferrer nofollow" ').replace(
    /(<a target="_blank" rel="noopener noreferrer nofollow" [^>]*?)\s(?:target|rel)="[^"]*"/g,
    '$1',
  );
}
