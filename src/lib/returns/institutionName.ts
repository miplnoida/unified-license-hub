/**
 * Name of an institution for its own portal users.
 *
 * The institution register is not readable by every approved member, so the
 * name embedded with a membership can be missing. The membership-gated
 * institution profile is then asked, and the neutral word is used only when
 * that is refused or unavailable too — a member must be able to tell their
 * institutions apart.
 */
export const UNNAMED_INSTITUTION = 'Entity';

export async function resolveInstitutionName(
  embeddedName: string | null | undefined,
  loadOwnProfileName: () => Promise<string | null | undefined>,
): Promise<string> {
  const embedded = embeddedName?.trim();
  if (embedded) return embedded;
  try {
    const own = (await loadOwnProfileName())?.trim();
    if (own) return own;
  } catch {
    // The profile read is refused or down: the neutral label is shown instead.
  }
  return UNNAMED_INSTITUTION;
}
