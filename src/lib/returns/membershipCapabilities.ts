/**
 * Resolves what an institution user may do with returns for one membership.
 *
 * The role's capability rows are readable by regulator staff only, so an
 * institution user's own read of them comes back empty. A Primary
 * Representative is known from the role itself; every other role is asked of
 * the server, one capability at a time, for the signed-in user only.
 */
export async function resolveMembershipCapabilities<C extends string>(
  all: readonly C[],
  isPrimaryRepresentative: boolean,
  ask: (capability: C) => Promise<boolean>,
): Promise<C[]> {
  if (isPrimaryRepresentative) return [...all];
  const answers = await Promise.all(all.map((c) => ask(c)));
  return all.filter((_, i) => answers[i] === true);
}
