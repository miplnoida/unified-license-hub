/**
 * The two managed legal pages. One place decides their keys, admin routes,
 * public addresses and which existing link labels point at them.
 */
export type PolicyPageKey = 'privacy_policy' | 'terms_conditions';
export type PolicyStatus = 'draft' | 'published' | 'archived';

export interface PolicyPageDefinition {
  key: PolicyPageKey;
  slug: string;
  label: string;
  publicPath: string;
  adminPath: string;
  description: string;
}

export const CONTENT_MODULE = 'content_management';

export const POLICY_PAGES: PolicyPageDefinition[] = [
  {
    key: 'privacy_policy',
    slug: 'privacy-policy',
    label: 'Privacy Policy',
    publicPath: '/privacy-policy',
    adminPath: '/settings/content/privacy-policy',
    description: 'How personal information is collected, used and protected.',
  },
  {
    key: 'terms_conditions',
    slug: 'terms-and-conditions',
    label: 'Terms & Conditions',
    publicPath: '/terms-and-conditions',
    adminPath: '/settings/content/terms-and-conditions',
    description: 'The terms that apply to using the portal.',
  },
];

export function policyPageBySlug(slug: string | undefined): PolicyPageDefinition | null {
  return POLICY_PAGES.find((p) => p.slug === slug) ?? null;
}

export function policyPageByKey(key: PolicyPageKey): PolicyPageDefinition {
  return POLICY_PAGES.find((p) => p.key === key)!;
}

/**
 * The managed public page a link label refers to, or null when the label is
 * about something else (for example a Data Protection Notice).
 */
export function policyPagePathForLabel(label: string | null | undefined): string | null {
  const text = (label ?? '').toLowerCase().replace(/\s+/g, ' ').trim();
  if (!text) return null;
  if (/\bprivacy (policy|notice|statement)\b/.test(text)) return '/privacy-policy';
  if (/\bterms\b/.test(text) && /\b(conditions?|service|use)\b/.test(text)) return '/terms-and-conditions';
  return null;
}

/** Existing links named after a managed page always open that page. */
export function resolvePolicyLink(label: string | null | undefined, href: string | null | undefined): string {
  return policyPagePathForLabel(label) ?? (href ?? '');
}

const POLICY_PHRASES: { pattern: RegExp; path: string }[] = [
  { pattern: /privacy\s+(?:policy|notice|statement)/i, path: '/privacy-policy' },
  { pattern: /terms\s*(?:&|and)\s*conditions?|terms\s+of\s+(?:service|use)/i, path: '/terms-and-conditions' },
];

/**
 * The managed pages a sentence names, as clickable segments. Lets any form
 * label such as "I agree to the Terms & Conditions" open the published page
 * without the form author configuring an address.
 */
export function policyLinksInLabel(label: string | null | undefined): { text: string; url: string; newTab: true }[] {
  const text = label ?? '';
  const found: { text: string; url: string; newTab: true }[] = [];
  for (const { pattern, path } of POLICY_PHRASES) {
    const match = pattern.exec(text);
    if (match) found.push({ text: match[0], url: path, newTab: true });
  }
  return found;
}

/** The two managed pages a footer must always offer, added only when no existing link opens them. */
export function withPolicyFooterLinks<T extends { label: string; href: string }>(links: T[] | null | undefined): { label: string; href: string }[] {
  const resolved = (links ?? []).map((l) => ({ ...l, href: resolvePolicyLink(l.label, l.href) }));
  const missing = POLICY_PAGES.filter((page) => !resolved.some((l) => l.href === page.publicPath))
    .map((page) => ({ label: page.label, href: page.publicPath }));
  return [...resolved, ...missing];
}

/** Mirrors the server rule: markup, non-breaking spaces and whitespace are not content. */
export function policyContentIsEmpty(html: string | null | undefined): boolean {
  return (html ?? '')
    .replace(/<[^>]*>/g, ' ')
    .replace(/&nbsp;/g, ' ')
    .replace(/\u00a0/g, ' ')
    .trim() === '';
}

export const POLICY_EMPTY_CONTENT_MESSAGE = 'Content cannot be empty. Add content before publishing.';
export const POLICY_TITLE_REQUIRED_MESSAGE = 'Page Title is required.';

export function policyStatusLabel(status: string | null | undefined): string {
  if (status === 'published') return 'Published';
  if (status === 'archived') return 'Archived';
  if (status === 'draft') return 'Draft';
  return 'Not created';
}

export function policyVersionLabel(version: number | null | undefined): string {
  return version ? `Version ${version}` : '—';
}
