/**
 * Where a signed-out visitor is sent when they open a signed-in page.
 * The intended address is kept only when it is a safe relative path.
 */
export function loginRedirectPath(pathname: string, search = '', hash = ''): string {
  const intended = `${pathname}${search}${hash}`;
  const isSafe = intended.startsWith('/') && !intended.startsWith('//');
  return isSafe && intended !== '/' ? `/login?redirect=${encodeURIComponent(intended)}` : '/login';
}
