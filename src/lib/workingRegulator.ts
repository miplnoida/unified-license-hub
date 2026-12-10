/**
 * Working regulator on configuration screens.
 *
 * The chooser offers only regulators the signed-in admin may manage. This is a
 * display rule: every save is still decided by the server.
 */
export interface RegulatorOption { id: string; name: string; code?: string | null }

/** One answer of the server's `user_regulator_scope_for` for a module/action. */
export interface RegulatorScopeAnswer {
  qualified?: boolean;
  all?: boolean;
  unscoped?: boolean;
  regulators?: string[];
}

/** Configuration permissions whose regulator scope decides what the chooser offers. */
export const CONFIG_SCOPE_CHECKS: Array<{ module: string; action: string }> = [
  { module: 'settings', action: 'edit' },
  { module: 'fee_management', action: 'edit' },
  { module: 'form_management', action: 'edit' },
  { module: 'workflow_management', action: 'manage_config' },
  { module: 'returns_management', action: 'edit' },
];

export function managedRegulators(input: {
  regulators: RegulatorOption[];
  isSuperAdmin: boolean;
  scopes: RegulatorScopeAnswer[];
  profileRegulatorId: string | null;
}): RegulatorOption[] {
  const { regulators, isSuperAdmin, scopes, profileRegulatorId } = input;
  if (isSuperAdmin) return regulators;
  const qualified = scopes.filter(s => s?.qualified);
  if (qualified.length === 0) return [];
  if (qualified.some(s => s.all)) return regulators;
  const ids = new Set<string>();
  for (const s of qualified) {
    for (const id of s.regulators ?? []) ids.add(id);
    // A permission with no explicit scope follows the officer's own regulator.
    if (s.unscoped && profileRegulatorId) ids.add(profileRegulatorId);
  }
  return regulators.filter(r => ids.has(r.id));
}

/**
 * Which regulator the screens work with. A remembered choice is kept only while
 * it is still one the admin may manage; otherwise an authorised one replaces it.
 */
export function resolveWorkingRegulator(
  rememberedId: string | null,
  managed: RegulatorOption[],
  preferredId: string | null = null,
): string | null {
  if (managed.length === 0) return null;
  if (rememberedId && managed.some(r => r.id === rememberedId)) return rememberedId;
  if (preferredId && managed.some(r => r.id === preferredId)) return preferredId;
  return managed[0].id;
}
