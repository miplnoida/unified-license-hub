import { parsePath } from 'react-router-dom';

/** Index hubs do not own the selection of their independent child pages. */
export function isSidebarPathActive(href: string | undefined, pathname: string): boolean {
  if (!href) return false;
  const target = parsePath(href).pathname;
  if (!target) return false;
  if (pathname === target) return true;
  if (target === '/' || target === '/admin') return false;
  return pathname.startsWith(target.endsWith('/') ? target : `${target}/`);
}

/** Selection is not a navigation lock; suppress only an ordinary repeat click. */
export function isSidebarRepeatClick(
  href: string | undefined,
  location: { pathname: string; search: string; hash: string },
  event: { button: number; ctrlKey: boolean; metaKey: boolean; shiftKey: boolean; altKey: boolean },
): boolean {
  if (!href || event.button !== 0 || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return false;
  const target = parsePath(href);
  return target.pathname === location.pathname
    && (target.search ?? '') === location.search
    && (target.hash ?? '') === location.hash;
}