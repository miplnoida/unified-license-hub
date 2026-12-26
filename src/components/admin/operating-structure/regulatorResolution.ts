import { useMemo } from 'react';
import { useQueries } from '@tanstack/react-query';
import {
  sectorRegulatorContext, useActiveRegulators, useRegulatorMandates, useSectors, useSubSectors, useSupervisedEntities,
} from '@/hooks/useOperatingStructure';

/**
 * Regulator derivation for the Operating Structure console.
 *
 * A regulator is NEVER picked from a list of every regulator record. It is
 * derived from the coverage the administrator is working on:
 *
 *   entity → sub-sector / sector → regulator
 *   sub-sector → parent sector → regulator
 *   sector → sectors.regulator_id
 *   sector without a regulator → the regulator of the licensing responsibility being edited, else the person's
 *   own recorded organisation (server rule), else refused
 *
 * When more than one active regulator could cover the same place (twin-peaks
 * style deployments) the area of work narrows the candidates through the active
 * regulator mandates. Nothing is ever silently defaulted to the first row.
 */
export type CoverageSelection = {
  functionId?: string;
  appliesTo: 'all' | 'sector' | 'sub_sector' | 'entity';
  values: string[];
  /** The person receiving the responsibility; decides the organisation for a sector that has no regulator. */
  userId?: string | null;
  /** Regulator of the licensing responsibility being edited: the explicit choice for a sector that has none. */
  explicitRegulatorId?: string | null;
};

export type RegulatorResolution = {
  /** Regulators genuinely valid for the current coverage + area of work. */
  candidates: { id: string; name: string }[];
  /** Set when exactly one candidate is valid — locked, not a default. */
  resolved: { id: string; name: string } | null;
  /** True when the deployment has a single active operational regulator. */
  singleRegulatorDeployment: boolean;
  /** Human explanation of how the regulator was derived, or why it could not be. */
  reason: string;
  /** True when coverage exists but no regulator mandate/linkage covers it. */
  notConfigured: boolean;
};

export function useRegulatorResolution(selection: CoverageSelection): RegulatorResolution {
  const regulators = useActiveRegulators();
  const sectors = useSectors();
  const subSectors = useSubSectors();
  const entities = useSupervisedEntities();
  const mandates = useRegulatorMandates();

  // The selection is a new object on every render, so its values are compared by content.
  const valuesKey = selection.values.join(',');
  const unassigned = useMemo(() => {
    const picked = selection.appliesTo === 'sector' ? selection.values
      : selection.appliesTo === 'sub_sector'
        ? selection.values.map((v) => (subSectors.data || []).find((s: any) => s.id === v)?.sector_id).filter(Boolean)
        : [];
    return Array.from(new Set(picked)).filter((id) =>
      (sectors.data || []).some((s: any) => s.id === id && !s.regulator_id)) as string[];
    // eslint-disable-next-line react-hooks/exhaustive-deps -- valuesKey stands for selection.values
  }, [selection.appliesTo, valuesKey, sectors.data, subSectors.data]);
  const contexts = useQueries({
    queries: unassigned.map((sectorId) => ({
      queryKey: ['os-sector-regulator', selection.userId, sectorId],
      enabled: !!selection.userId && !selection.explicitRegulatorId,
      staleTime: 0,
      queryFn: () => sectorRegulatorContext(selection.userId!, sectorId),
    })),
  });
  const contextKey = contexts.map((c) => c.data?.regulator_id || c.data?.problem || (c.error ? 'error' : '')).join('|');

  return useMemo(() => {
    const active = (regulators.data || []).map((r: any) => ({ id: r.id, name: r.name }));
    const byId = new Map(active.map((r) => [r.id, r]));
    const single = active.length === 1;
    const empty = (reason: string, notConfigured = false): RegulatorResolution => ({
      candidates: [], resolved: null, singleRegulatorDeployment: single, reason, notConfigured,
    });

    if (!active.length) return empty('No active regulator is configured.', true);

    const subById = new Map((subSectors.data || []).map((s: any) => [s.id, s]));
    const entById = new Map((entities.data || []).map((e: any) => [e.id, e]));

    // 1. Derive the sectors the selection touches.
    const sectorIds = new Set<string>();
    if (selection.appliesTo === 'sector') selection.values.forEach((v) => sectorIds.add(v));
    else if (selection.appliesTo === 'sub_sector')
      selection.values.forEach((v) => {
        const parent = subById.get(v)?.sector_id;
        if (parent) sectorIds.add(parent);
      });
    else if (selection.appliesTo === 'entity')
      selection.values.forEach((v) => {
        const ent: any = entById.get(v);
        const sector = ent?.sector_id || (ent?.sub_sector_id ? subById.get(ent.sub_sector_id)?.sector_id : null);
        if (sector) sectorIds.add(sector);
      });

    // 2. Whole-population responsibility: only the deployment's active regulators apply.
    if (selection.appliesTo === 'all' || sectorIds.size === 0) {
      if (selection.appliesTo !== 'all' && selection.values.length > 0)
        return empty('The selected coverage is not linked to a sector, so no regulator can be derived.', true);
      return {
        candidates: active,
        resolved: single ? active[0] : null,
        singleRegulatorDeployment: single,
        reason: single
          ? 'Only one active regulator is configured for this deployment.'
          : 'Select a sector, sub-sector or entity so the regulator can be derived.',
        notConfigured: false,
      };
    }

    // 3. Regulator that owns each derived sector.
    const owners = new Set<string>();
    for (const s of sectors.data || []) {
      if (sectorIds.has((s as any).id) && (s as any).regulator_id && byId.has((s as any).regulator_id))
        owners.add((s as any).regulator_id);
    }

    // A sector with no regulator takes the one named on the responsibility being edited, or the person's own
    // organisation; otherwise the assignment is refused. The server makes the same check on save.
    if (unassigned.length) {
      const explicit = selection.explicitRegulatorId ? byId.get(selection.explicitRegulatorId) : null;
      if (selection.explicitRegulatorId) {
        if (!explicit) return empty('The regulator of this responsibility is not active.', true);
        if ([...owners].some((id) => id !== explicit.id))
          return empty('The selected sectors belong to different regulators. Record them separately.', true);
        return {
          candidates: [explicit], resolved: explicit, singleRegulatorDeployment: single,
          reason: 'The sector has no regulator; the regulator of this responsibility is used.', notConfigured: false,
        };
      }
      if (!selection.userId) return empty('Select a person first; this sector has no regulator of its own.', true);
      for (const c of contexts) {
        if (c.data?.regulator_id && byId.has(c.data.regulator_id)) owners.add(c.data.regulator_id);
        else return empty(c.isLoading ? 'Checking the person’s organisation…' : c.data?.problem || 'The person’s organisation could not be checked.', true);
      }
      const own = [...owners];
      if (own.length > 1) return empty('The selected sectors belong to different regulators. Record them separately.', true);
      return {
        candidates: [byId.get(own[0])!], resolved: byId.get(own[0])!, singleRegulatorDeployment: single,
        reason: 'The sector has no regulator; the person’s own organisation is used.', notConfigured: false,
      };
    }

    // 4. Function-aware narrowing through active mandates for the same place.
    const rows = (mandates.data?.mandates || []).filter(
      (m: any) =>
        String(m.status || '').toLowerCase() === 'active' &&
        byId.has(m.regulator_id) &&
        (!selection.functionId || m.regulatory_function_id === selection.functionId) &&
        (!m.sector_id || sectorIds.has(m.sector_id)),
    );
    const mandated = new Set<string>(rows.map((m: any) => m.regulator_id));

    let ids: string[];
    let how: string;
    if (mandated.size && owners.size) {
      const both = [...mandated].filter((id) => owners.has(id));
      // A mandate over a whole regulator covers its own sectors only; another regulator's sector needs a mandate naming it.
      const named = rows.filter((m: any) => m.sector_id).map((m: any) => m.regulator_id as string);
      ids = both.length ? both : named.length ? [...new Set(named)] : [...owners];
      how = 'Derived from the selected coverage and the active regulator mandate for this area of work.';
    } else if (mandated.size) {
      ids = [...mandated];
      how = 'Derived from the active regulator mandate for this area of work and coverage.';
    } else {
      ids = [...owners];
      how = 'Derived from the selected coverage.';
    }

    if (!ids.length) return empty('REGULATOR COVERAGE NOT CONFIGURED', true);

    const candidates = ids.map((id) => byId.get(id)!).filter(Boolean);
    return {
      candidates,
      resolved: candidates.length === 1 ? candidates[0] : null,
      singleRegulatorDeployment: single,
      reason:
        candidates.length === 1
          ? how
          : 'More than one regulator holds a mandate for this area of work and coverage — choose which one this responsibility belongs to.',
      notConfigured: false,
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps -- valuesKey and contextKey stand for the lists they are built from
  }, [
    regulators.data, sectors.data, subSectors.data, entities.data, mandates.data,
    selection.appliesTo, selection.functionId, valuesKey, selection.userId, selection.explicitRegulatorId, contextKey,
  ]);
}
