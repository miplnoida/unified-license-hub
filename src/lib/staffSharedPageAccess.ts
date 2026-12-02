/**
 * Pages shared between the institution portal and staff (Applications,
 * Payments). Staff open them only when their role covers one of the page's
 * modules; Super Administrators always may. Records stay scoped server-side.
 */
export const APPLICATIONS_STAFF_MODULES = ['application_management', 'licensing'];
export const PAYMENTS_STAFF_MODULES = ['application_management', 'fee_management'];

export function staffMayOpenSharedPage(
  modules: string[],
  ctx: { isBypassRole: boolean; hasModuleAccess: (module: string) => boolean },
): boolean {
  if (ctx.isBypassRole) return true;
  return modules.some((m) => ctx.hasModuleAccess(m));
}
