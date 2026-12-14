/** Tabs of the institution page that a link may open through `?tab=`. */
export const LICENSEE_DETAIL_LINKABLE_TABS = [
  'background', 'licenses', 'documents', 'products-channels', 'risk', 'supervisory', 'audit', 'web-users', 'ppoc',
] as const;

export const LICENSEE_DETAIL_DEFAULT_TAB = 'background';

/** The tab named in the link when it is a known one; otherwise the usual first tab. */
export function licenseeTabFromParam(param: string | null | undefined): string {
  return (LICENSEE_DETAIL_LINKABLE_TABS as readonly string[]).includes(String(param ?? ''))
    ? String(param)
    : LICENSEE_DETAIL_DEFAULT_TAB;
}
