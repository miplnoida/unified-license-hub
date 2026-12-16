import React, { createContext, useContext, useState, useCallback, ReactNode, useEffect, useMemo } from 'react';
import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';
import { CONFIG_SCOPE_CHECKS, managedRegulators as computeManaged, resolveWorkingRegulator, type RegulatorScopeAnswer } from '@/lib/workingRegulator';

export interface Regulator {
  id: string;
  name: string;
  code: string;
  description: string | null;
  logo_url: string | null;
  status: string;
  settings: Record<string, any>;
  created_at: string;
  updated_at: string;
}

interface RegulatorContextType {
  activeRegulatorId: string | null;
  activeRegulator: Regulator | null;
  regulators: Regulator[];
  /** Regulators the signed-in admin may manage; the only ones the chooser offers. */
  managedRegulators: Regulator[];
  /** Regulators the admin may manage for one configuration area (settings, fee_management, ...). */
  managedRegulatorsFor: (module: string) => Regulator[];
  /** True once the managed list is known for a staff account. */
  managedReady: boolean;
  isLoading: boolean;
  /** Set when the regulator list or the admin's regulator authority could not be read. */
  loadError: Error | null;
  /** Re-reads whatever failed. */
  retryLoad: () => void;
  setActiveRegulator: (id: string) => void;
  clearActiveRegulator: () => void;
}

const RegulatorContext = createContext<RegulatorContextType | undefined>(undefined);

const STORAGE_KEY = 'active-regulator-id';

function getStoredRegulatorId(): string | null {
  try { return localStorage.getItem(STORAGE_KEY); } catch { return null; }
}

function persistRegulatorId(id: string | null) {
  try {
    if (id) localStorage.setItem(STORAGE_KEY, id);
    else localStorage.removeItem(STORAGE_KEY);
  } catch { /* storage unavailable */ }
}

function pickDefaultRegulator(regulators: Regulator[]): Regulator | null {
  if (regulators.length === 0) return null;

  return (
    regulators.find(r => r.settings?.default === true || r.settings?.is_default === true) ||
    regulators.find(r => String(r.code).toUpperCase() === 'R001') ||
    regulators.find(r => /\bolras\b/i.test(`${r.name} ${r.code}`)) ||
    regulators[0]
  );
}

export function RegulatorProvider({ children }: { children: ReactNode }) {
  const [activeRegulatorId, setActiveRegulatorId] = useState<string | null>(() => getStoredRegulatorId());
  const { user } = useAuth();

  const { data: regulators = [], isLoading, error: regulatorsError, refetch: refetchRegulators } = useQuery({
    queryKey: ['regulators', user?.id],
    enabled: !!user,
    queryFn: async () => {
      const { data, error } = await (supabase.from('regulators' as any).select('*').eq('status', 'active').order('name') as any);
      if (error) throw error;
      return (data || []) as Regulator[];
    },
  });

  const role = String(user?.baseRole ?? user?.role ?? '');
  const isStaff = !!user && !['applicant', 'licensee', 'licensee_primary', 'licensee_secondary', 'complainant', ''].includes(role) && !user.isPreLicensee;
  const isSuperAdmin = role === 'super_admin';

  const { data: scopeAnswer, isLoading: scopeLoading, error: scopeError, refetch: refetchScope } = useQuery({
    queryKey: ['managed-regulator-scope', user?.id],
    enabled: isStaff && !isSuperAdmin,
    queryFn: async () => {
      const [profileRes, ...scopeRes] = await Promise.all([
        supabase.from('profiles').select('regulator_id').eq('id', user!.id).maybeSingle() as any,
        ...CONFIG_SCOPE_CHECKS.map(c => (supabase.rpc as any)('user_regulator_scope_for', { _user_id: user!.id, _module: c.module, _action: c.action })),
      ]);
      if (profileRes.error) throw profileRes.error;
      const scopes: RegulatorScopeAnswer[] = [];
      for (const r of scopeRes) { if (r.error) throw r.error; scopes.push((r.data ?? {}) as RegulatorScopeAnswer); }
      return { profileRegulatorId: (profileRes.data?.regulator_id ?? null) as string | null, scopes };
    },
  });

  const managedReady = isStaff && !isLoading && (isSuperAdmin || (!scopeLoading && !!scopeAnswer));
  const managed = useMemo<Regulator[]>(() => {
    if (!managedReady) return [];
    return computeManaged({
      regulators, isSuperAdmin,
      scopes: scopeAnswer?.scopes ?? [],
      profileRegulatorId: scopeAnswer?.profileRegulatorId ?? null,
    }) as Regulator[];
  }, [managedReady, regulators, isSuperAdmin, scopeAnswer]);

  const managedRegulatorsFor = useCallback((module: string): Regulator[] => {
    if (!managedReady) return [];
    const idx = CONFIG_SCOPE_CHECKS.findIndex(c => c.module === module);
    const scopes = idx >= 0 && scopeAnswer?.scopes[idx] ? [scopeAnswer.scopes[idx]] : (scopeAnswer?.scopes ?? []);
    return computeManaged({
      regulators, isSuperAdmin, scopes,
      profileRegulatorId: scopeAnswer?.profileRegulatorId ?? null,
    }) as Regulator[];
  }, [managedReady, regulators, isSuperAdmin, scopeAnswer]);

  // Staff: a remembered regulator that the admin may no longer manage is
  // replaced by an authorised one.
  useEffect(() => {
    if (!managedReady || managed.length === 0) return;
    const next = resolveWorkingRegulator(activeRegulatorId, managed, scopeAnswer?.profileRegulatorId ?? null);
    if (next && next !== activeRegulatorId) {
      setActiveRegulatorId(next);
      persistRegulatorId(next);
    }
  }, [managedReady, managed, activeRegulatorId, scopeAnswer]);

  // Auto-select a valid regulator. Custom domains can have their own localStorage,
  // so stale or alphabetically selected contexts must be corrected before scoped
  // admin pages query empty data sets.
  useEffect(() => {
    if (isLoading || regulators.length === 0) return;
    if (isStaff && (!managedReady || managed.length > 0)) return;

    const selected = activeRegulatorId
      ? regulators.find(r => r.id === activeRegulatorId)
      : null;

    if (selected) return;

    const fallback = pickDefaultRegulator(regulators);
    if (fallback) {
      setActiveRegulatorId(fallback.id);
      persistRegulatorId(fallback.id);
    }
  }, [regulators, activeRegulatorId, isLoading, isStaff, managedReady, managed]);

  const activeRegulator = useMemo(
    () => regulators.find(r => r.id === activeRegulatorId) || null,
    [regulators, activeRegulatorId],
  );

  // localStorage remembers a preference only; it is never authority. Every
  // server read and write re-derives the actor's regulator authority, so a
  // tampered stored id cannot widen scope. A stored id that is not an active
  // regulator is discarded here as well.
  const setActiveRegulator = useCallback((id: string) => {
    if (!regulators.some(r => r.id === id)) return;
    if (managed.length > 0 && !managed.some(r => r.id === id)) return;
    setActiveRegulatorId(id);
    persistRegulatorId(id);
  }, [regulators, managed]);

  const loadError = ((regulatorsError ?? scopeError) as Error | null) ?? null;
  const retryLoad = useCallback(() => {
    if (regulatorsError) void refetchRegulators();
    if (scopeError) void refetchScope();
  }, [regulatorsError, scopeError, refetchRegulators, refetchScope]);

  const clearActiveRegulator = useCallback(() => {
    setActiveRegulatorId(null);
    persistRegulatorId(null);
  }, []);

  return (
    <RegulatorContext.Provider value={{ activeRegulatorId, activeRegulator, regulators, managedRegulators: managed, managedRegulatorsFor, managedReady, isLoading, loadError, retryLoad, setActiveRegulator, clearActiveRegulator }}>
      {children}
    </RegulatorContext.Provider>
  );
}

export function useRegulator() {
  const context = useContext(RegulatorContext);
  if (!context) throw new Error('useRegulator must be used within RegulatorProvider');
  return context;
}
