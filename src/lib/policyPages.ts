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
