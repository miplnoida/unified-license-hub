import type { NavItem, NavSection } from '@/config/navigation';

/** Run after permission/package pruning; never substitute an unauthorized link. */
export function singlePaymentNavigation(sections: NavSection[]): NavSection[] {
  const payments: NavItem[] = [];
  const collect = (items: NavItem[]) => items.forEach((item) => {
    if (item.href === '/payments') payments.push(item);
    if (item.children) collect(item.children);
  });
  sections.forEach((section) => collect(section.items));
  if (payments.length < 2) return sections;
  // Keep the Finance workspace over the personal shortcut when both survived.
  const chosen = payments.find((item) => item.key !== 'nav_payments_payment_history') ?? payments[0];
  let retained = false;
  const prune = (items: NavItem[]): NavItem[] => items.flatMap((item) => {
    if (item.href === '/payments') {
      if (item !== chosen || retained) return [];
      retained = true;
    }
    if (item.children?.length) {
      const children = prune(item.children);
      return children.length ? [{ ...item, children }] : [];
    }
    return [item];
  });
  return sections.map((section) => ({ ...section, items: prune(section.items) }))
    .filter((section) => section.items.length > 0);
}