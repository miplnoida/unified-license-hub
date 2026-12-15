import DOMPurify from 'dompurify';

// Formatting the content editor can produce: headings, emphasis, fonts,
// colours, lists, links, tables and text alignment. Everything else is removed
// before display.
const ALLOWED_TAGS = [
  'h2', 'h3', 'h4', 'p', 'br', 'strong', 'b', 'em', 'i', 'u', 's', 'span',
  'ul', 'ol', 'li', 'blockquote', 'hr', 'a',
  'figure', 'table', 'colgroup', 'col', 'thead', 'tbody', 'tr', 'th', 'td',
];
const ALLOWED_ATTR = ['href', 'style', 'colspan', 'rowspan'];

// The only styling kept: what the editor's font, colour, alignment and table
// tools write. Values that could load or run anything are dropped.
const ALLOWED_STYLE = /^(text-align|color|background-color|font-size|font-family|vertical-align|width|height|padding|float|border(-(top|right|bottom|left))?(-(color|style|width))?|border-collapse)$/;
const SAFE_VALUE = /^[\w\s#.,%()'"\-/]+$/;

/** Keeps only the allowed style declarations of one style attribute. */
export function policySafeStyle(style: string | null | undefined): string {
  return (style ?? '')
    .split(';')
    .map((declaration) => {
      const at = declaration.indexOf(':');
      if (at < 0) return null;
      const property = declaration.slice(0, at).trim().toLowerCase();
      const value = declaration.slice(at + 1).trim();
      if (!ALLOWED_STYLE.test(property) || !value || !SAFE_VALUE.test(value)) return null;
      if (/url\s*\(|expression|javascript|@import|\\/i.test(value)) return null;
      return `${property}: ${value}`;
    })
    .filter(Boolean)
    .join('; ');
}

// A private instance, so these hooks never affect other sanitisers in the app.
const purifier = typeof window !== 'undefined' ? DOMPurify(window) : null;

purifier?.addHook('uponSanitizeAttribute', (_node, data) => {
  if (data.attrName !== 'style') return;
  const safe = policySafeStyle(data.attrValue);
  if (safe) data.attrValue = safe;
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
    // Not addresses: the style is narrowed by the hook above, spans are numbers.
    ADD_URI_SAFE_ATTR: ['style', 'colspan', 'rowspan'],
    ALLOW_DATA_ATTR: false,
  });
}
