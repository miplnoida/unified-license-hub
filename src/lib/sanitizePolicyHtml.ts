import DOMPurify from 'dompurify';

// Formatting the content editor can produce: headings, emphasis, lists, links,
// tables and text alignment. Everything else is removed before display.
const ALLOWED_TAGS = [
  'h2', 'h3', 'h4', 'p', 'br', 'strong', 'b', 'em', 'i', 'u', 's',
  'ul', 'ol', 'li', 'blockquote', 'hr', 'a',
  'table', 'thead', 'tbody', 'tr', 'th', 'td',
];
const ALLOWED_ATTR = ['href', 'style', 'colspan', 'rowspan'];
const ALIGN = /text-align\s*:\s*(left|center|right|justify)/i;

// A private instance, so these hooks never affect other sanitisers in the app.
const purifier = typeof window !== 'undefined' ? DOMPurify(window) : null;

purifier?.addHook('uponSanitizeAttribute', (_node, data) => {
  if (data.attrName !== 'style') return;
  const match = ALIGN.exec(data.attrValue ?? '');
  if (match) data.attrValue = `text-align: ${match[1].toLowerCase()}`;
  else data.keepAttr = false;
});

purifier?.addHook('afterSanitizeAttributes', (node) => {
  if (node.tagName === 'A') {
    node.setAttribute('target', '_blank');
    node.setAttribute('rel', 'noopener noreferrer');
  }
});

/** Makes stored page content safe to show to administrators and the public. */
export function sanitizePolicyHtml(html: string | null | undefined): string {
  if (!purifier) return '';
  return purifier.sanitize(html ?? '', {
    ALLOWED_TAGS,
    ALLOWED_ATTR,
    ALLOWED_URI_REGEXP: /^(?:https?:|mailto:|tel:|\/(?!\/))/i,
    // Not addresses: the alignment style is narrowed by the hook above, spans are numbers.
    ADD_URI_SAFE_ATTR: ['style', 'colspan', 'rowspan'],
    ALLOW_DATA_ATTR: false,
  });
}
