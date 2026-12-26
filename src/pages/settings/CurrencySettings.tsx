/* eslint-disable react-refresh/only-export-components -- helpers are kept beside the screen that owns them; this rule concerns live reload while developing only */
/**
 * F6-X — Currency & Exchange Rate administration.
 *
 * Regulator-facing surface for the governed monetary contract:
 *  - currency master (codes, symbols, precision, active state)
 *  - base / reporting currency and accepted settlement currencies
 *  - effective-dated exchange rates with regime and maker-checker approval
 *
 * Nothing on this page prices anything. Every write goes through a governed
 * server routine (`currency_master_save`, `monetary_config_save`,
 * `fx_rate_propose`, `fx_rate_decide`, `fx_rate_supersede`) and the server
 * remains the sole authority on configuration, rates and conversions.
 */
import { useMemo, useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Loader2 } from 'lucide-react';
import { toast } from 'sonner';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Badge } from '@/components/ui/badge';
import { Switch } from '@/components/ui/switch';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import {
  Select, SelectContent, SelectItem, SelectTrigger, SelectValue,
} from '@/components/ui/select';
import { supabase } from '@/integrations/supabase/client';
import type { Json } from '@/integrations/supabase/types';
import { PermissionGate } from '@/components/auth/PermissionGate';
import { formatDateOnly } from '@/lib/datetime';
import { useRegulator } from '@/contexts/RegulatorContext';
import { useAuth } from '@/contexts/AuthContext';
import { regulatorCurrencySetupState, currencySetupErrorMessage, PLATFORM_DEFAULT } from '@/lib/regulatorCurrencySetup';

type Row = Record<string, any>;

const REGIMES = [
  { value: 'MARKET', label: 'Market (per effective date)' },
  { value: 'EFFECTIVE_UNTIL_CHANGED', label: 'Effective until changed' },
  { value: 'FIXED', label: 'Fixed / pegged' },
];

/** Plain wording for the exchange-rate refusals the server can return. */
export function fxErrorMessage(e: any, fallback: string): string {
  const m = String(e?.message ?? '');
  if (m.includes('FX_MAKER_CHECKER')) return 'You proposed this rate, so a different officer must approve it.';
  if (m.includes('FX_FORBIDDEN')) return 'You cannot set exchange rates for this regulator. A rate shared by all regulators can be set only by a Super Administrator.';
  if (m.includes('FX_SAME_CURRENCY')) return 'Choose two different currencies.';
  if (m.includes('FX_CURRENCY')) return 'Choose two active currencies from the list.';
  if (m.includes('FX_RATE_INVALID')) return 'Enter a rate greater than 0.';
  if (m.includes('FX_EFFECTIVE_RANGE_INVALID')) return 'The end date cannot be before the start date.';
  if (m.includes('FX_EFFECTIVE_DATE_REQUIRED')) return 'Enter the date the rate starts.';
  if (m.includes('FX_BACKDATING_NOT_AUTHORISED')) return 'A rate starting before today needs settings authority.';
  if (m.includes('FX_RATE_ALREADY_DECIDED')) return 'This rate has already been decided.';
  if (m.includes('FX_RATE_NOT_FOUND')) return 'This rate is not available to you.';
  if (m.includes('FX_RATE_NOT_APPROVED')) return 'Only an approved rate can be replaced.';
  return fallback;
}

export default function CurrencySettings() {
  const qc = useQueryClient();

  const currencies = useQuery({
    queryKey: ['currency_master'],
    queryFn: async () => {
      const { data, error } = await supabase
        .from('currencies')
        .select('code, name, display_symbol, decimal_precision, is_active')
        .order('code');
      if (error) throw error;
      return (data ?? []) as Row[];
    },
  });

  const config = useQuery({
    queryKey: ['monetary_config_resolved'],
    queryFn: async () => {
      const { data, error } = await supabase.rpc('monetary_config_resolve');
      if (error) throw error;
      return (data ?? null) as Row | null;
    },
    retry: false,
  });

  const rates = useQuery({
    queryKey: ['fx_rates_admin'],
    queryFn: async () => {
      const { data, error } = await supabase
        .from('fx_rates')
        .select('*')
        .order('effective_from', { ascending: false })
        .limit(200);
      if (error) throw error;
      return (data ?? []) as Row[];
    },
  });

  const activeCodes = useMemo(
    () => (currencies.data ?? []).filter((c) => c.is_active).map((c) => String(c.code)),
    [currencies.data],
  );

  /* ---------------------------------------------------------------- master */
  const [master, setMaster] = useState({ code: '', name: '', symbol: '', precision: '2' });
  const saveCurrency = useMutation({
    mutationFn: async () => {
      const { data, error } = await supabase.rpc('currency_master_save', {
        _code: master.code.trim().toUpperCase(),
        _name: master.name.trim() || null,
        _display_symbol: master.symbol.trim() || null,
        _decimal_precision: Number(master.precision),
        _is_active: true,
        _reason: 'Currency master maintained from Currency & FX settings',
      });
      if (error) throw error;
      return data;
    },
    onSuccess: () => {
      toast.success('Currency saved.');
      setMaster({ code: '', name: '', symbol: '', precision: '2' });
      qc.invalidateQueries({ queryKey: ['currency_master'] });
    },
    onError: (e: any) => toast.error(e?.message ?? 'Could not save the currency.'),
  });

  const toggleCurrency = useMutation({
    mutationFn: async (row: Row) => {
      const { error } = await supabase.rpc('currency_master_save', {
        _code: String(row.code),
        _is_active: !row.is_active,
        _reason: 'Currency active state changed from Currency & FX settings',
      });
      if (error) throw error;
    },
    onSuccess: () => qc.invalidateQueries({ queryKey: ['currency_master'] }),
    onError: (e: any) => toast.error(e?.message ?? 'Could not update the currency.'),
  });

  /* ---------------------------------------------------------------- config */
  const [base, setBase] = useState('');
  const [reporting, setReporting] = useState('');
  // Which setup the card edits: the platform default, or one regulator's own setup.
  const { managedRegulatorsFor, regulators: allRegulators } = useRegulator();
  const { user } = useAuth();
  const isSuperAdmin = String(user?.baseRole ?? user?.role ?? '') === 'super_admin';
  const configRegulators = managedRegulatorsFor('settings');
  const rateRegulators = managedRegulatorsFor('fee_management');
  const regulatorNames = new Map(allRegulators.map((r) => [r.id, r.name]));
  const [configScope, setConfigScope] = useState<string>(PLATFORM_DEFAULT);
  const scopeConfig = useQuery({
    queryKey: ['monetary_config_resolved', 'scope', configScope],
    enabled: configScope !== PLATFORM_DEFAULT,
    queryFn: async () => {
      const { data, error } = await supabase.rpc('monetary_config_resolve', { _regulator_id: configScope });
      if (error) throw error;
      return (data ?? null) as Row | null;
    },
    retry: false,
  });
  const setupState = regulatorCurrencySetupState(
    configScope, configScope === PLATFORM_DEFAULT ? config.data : scopeConfig.data,
    configScope !== PLATFORM_DEFAULT && (scopeConfig.isLoading || !!scopeConfig.error));
  const saveConfig = useMutation({
    mutationFn: async () => {
      if (setupState.kind === 'unknown') throw new Error('The current setup could not be read. Try again.');
      if (setupState.kind === 'missing') {
        if (!base || !reporting) throw new Error('Choose both a base and a reporting currency for this regulator.');
        const { error } = await (supabase as any).rpc('monetary_config_regulator_setup', {
          _regulator_id: configScope, _base_currency: base, _reporting_currency: reporting,
          _reason: 'Regulator currency set up from Currency & FX settings',
        });
        if (error) throw error;
        return;
      }
      const payload: Record<string, unknown> = {};
      if (base) payload.base_currency = base;
      if (reporting) payload.reporting_currency = reporting;
      if (!Object.keys(payload).length) throw new Error('Choose a base or reporting currency first.');
      const { error } = await supabase.rpc('monetary_config_save', {
        _payload: payload as Json,
        _regulator_id: configScope === PLATFORM_DEFAULT ? null : configScope,
        _reason: 'Monetary configuration updated from Currency & FX settings',
      } as any);
      if (error) throw error;
    },
    onSuccess: () => {
      toast.success(setupState.kind === 'missing' ? 'Currency set up for the regulator.' : 'Monetary configuration updated.');
      setBase(''); setReporting('');
      qc.invalidateQueries({ queryKey: ['monetary_config_resolved'] });
    },
    onError: (e: any) => toast.error(currencySetupErrorMessage(e, 'Could not update the configuration.')),
  });

  /* ----------------------------------------------------------------- rates */
  const [rate, setRate] = useState({
    from: '', to: '', value: '', effective_from: '', effective_to: '',
    regime: 'EFFECTIVE_UNTIL_CHANGED', reference: '',
  });
  // Which regulator a new rate is for; a shared rate is a Super Administrator decision.
  const [rateScope, setRateScope] = useState<string>('');
  const proposeRate = useMutation({
    mutationFn: async () => {
      const { error } = await supabase.rpc('fx_rate_propose', {
        _from: rate.from,
        _to: rate.to,
        _rate: Number(rate.value),
        _effective_from: rate.effective_from,
        _effective_to: rate.effective_to || null,
        _regime: rate.regime,
        _provenance_reference: rate.reference.trim() || null,
        _regulator_id: rateScope === PLATFORM_DEFAULT ? null : rateScope,
      } as any);
      if (error) throw error;
    },
    onSuccess: () => {
      toast.success('Rate proposed — it must be approved by a different officer.');
      setRate({ from: '', to: '', value: '', effective_from: '', effective_to: '', regime: 'EFFECTIVE_UNTIL_CHANGED', reference: '' });
      qc.invalidateQueries({ queryKey: ['fx_rates_admin'] });
    },
    onError: (e: any) => toast.error(fxErrorMessage(e, 'Could not propose the rate.')),
  });

  const decideRate = useMutation({
    mutationFn: async ({ id, approve }: { id: string; approve: boolean }) => {
      const { error } = await supabase.rpc('fx_rate_decide', { _rate_id: id, _approve: approve });
      if (error) throw error;
    },
    onSuccess: () => {
      toast.success('Decision recorded.');
      qc.invalidateQueries({ queryKey: ['fx_rates_admin'] });
    },
    onError: (e: any) => toast.error(fxErrorMessage(e, 'Could not record the decision.')),
  });

  const supersede = useMutation({
    mutationFn: async (id: string) => {
      const { error } = await supabase.rpc('fx_rate_supersede', {
        _rate_id: id,
        _reason: 'Superseded from Currency & FX settings',
      });
      if (error) throw error;
    },
    onSuccess: () => {
      toast.success('Rate superseded — historical conversions are unchanged.');
      qc.invalidateQueries({ queryKey: ['fx_rates_admin'] });
    },
    onError: (e: any) => toast.error(fxErrorMessage(e, 'Could not supersede the rate.')),
  });

  const cfg = config.data;

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <PageHeader
          title="Currency & exchange rates"
          description="Base and reporting currency, the currency master, and effective-dated exchange rates. All figures of record are produced by the server."
        />

        <Card>
          <CardHeader><CardTitle className="text-base">Current monetary configuration</CardTitle></CardHeader>
          <CardContent className="space-y-3 text-sm">
            {config.isLoading ? (
              <div className="flex items-center gap-2 text-muted-foreground"><Loader2 className="h-4 w-4 animate-spin" />Loading…</div>
            ) : config.error || !cfg ? (
              <p className="text-destructive">
                No monetary configuration is in force. Fees and payments fail closed until a base and reporting currency are configured.
              </p>
            ) : (
              <div className="grid gap-3 sm:grid-cols-3">
                <div><p className="text-xs text-muted-foreground">Base currency</p><p className="font-mono font-medium">{cfg.base_currency}</p></div>
                <div><p className="text-xs text-muted-foreground">Reporting currency</p><p className="font-mono font-medium">{cfg.reporting_currency}</p></div>
                <div><p className="text-xs text-muted-foreground">Cross-currency settlement</p><p className="font-mono">{cfg.cross_currency_settlement_allowed ? 'Allowed' : 'Not allowed'}</p></div>
              </div>
            )}
          </CardContent>
        </Card>

        <Tabs defaultValue="rates">
          <TabsList>
            <TabsTrigger value="rates">Exchange rates</TabsTrigger>
            <TabsTrigger value="currencies">Currency master</TabsTrigger>
            <TabsTrigger value="configuration">Configuration</TabsTrigger>
          </TabsList>

          {/* ------------------------------------------------------- rates */}
          <TabsContent value="rates" className="space-y-4 pt-4">
            <PermissionGate module="fee_management" action="edit">
              <Card>
                <CardHeader><CardTitle className="text-base">Propose a rate</CardTitle></CardHeader>
                <CardContent className="grid gap-3 sm:grid-cols-3">
                  <div className="space-y-1 sm:col-span-3">
                    <Label htmlFor="fx-rate-scope">Rate applies to <span className="text-destructive">*</span></Label>
                    <Select value={rateScope} onValueChange={setRateScope}>
                      <SelectTrigger id="fx-rate-scope" className="sm:max-w-md"><SelectValue placeholder="Select a regulator" /></SelectTrigger>
                      <SelectContent>
                        {isSuperAdmin && <SelectItem value={PLATFORM_DEFAULT}>All regulators (shared rate)</SelectItem>}
                        {rateRegulators.map((r) => <SelectItem key={r.id} value={r.id}>{r.name}</SelectItem>)}
                      </SelectContent>
                    </Select>
                  </div>
                  <div className="space-y-1">
                    <Label htmlFor="fx-rate-from">From</Label>
                    <Select value={rate.from} onValueChange={(v) => setRate((r) => ({ ...r, from: v }))}>
                      <SelectTrigger id="fx-rate-from"><SelectValue placeholder="Currency" /></SelectTrigger>
                      <SelectContent>{activeCodes.map((c) => <SelectItem key={c} value={c}>{c}</SelectItem>)}</SelectContent>
                    </Select>
                  </div>
                  <div className="space-y-1">
                    <Label htmlFor="fx-rate-to">To</Label>
                    <Select value={rate.to} onValueChange={(v) => setRate((r) => ({ ...r, to: v }))}>
                      <SelectTrigger id="fx-rate-to"><SelectValue placeholder="Currency" /></SelectTrigger>
                      <SelectContent>{activeCodes.map((c) => <SelectItem key={c} value={c}>{c}</SelectItem>)}</SelectContent>
                    </Select>
                  </div>
                  <div className="space-y-1">
                    <Label htmlFor="fx-rate-value">Units of “to” per one “from”</Label>
                    <Input id="fx-rate-value" inputMode="decimal" value={rate.value} onChange={(e) => setRate((r) => ({ ...r, value: e.target.value }))} />
                  </div>
                  <div className="space-y-1">
                    <Label htmlFor="fx-rate-from-date">Effective from</Label>
                    <Input id="fx-rate-from-date" type="date" value={rate.effective_from} onChange={(e) => setRate((r) => ({ ...r, effective_from: e.target.value }))} />
                  </div>
                  <div className="space-y-1">
                    <Label>Effective to (optional)</Label>
                    <Input type="date" value={rate.effective_to} onChange={(e) => setRate((r) => ({ ...r, effective_to: e.target.value }))} />
                  </div>
                  <div className="space-y-1">
                    <Label>Regime</Label>
                    <Select value={rate.regime} onValueChange={(v) => setRate((r) => ({ ...r, regime: v }))}>
                      <SelectTrigger><SelectValue /></SelectTrigger>
                      <SelectContent>{REGIMES.map((r) => <SelectItem key={r.value} value={r.value}>{r.label}</SelectItem>)}</SelectContent>
                    </Select>
                  </div>
                  <div className="space-y-1 sm:col-span-2">
                    <Label htmlFor="fx-rate-reference">Source reference</Label>
                    <Input id="fx-rate-reference" value={rate.reference} onChange={(e) => setRate((r) => ({ ...r, reference: e.target.value }))} placeholder="e.g. central bank circular reference" />
                  </div>
                  <div className="flex items-end">
                    <Button
                      data-rbac="fee_management.edit"
                      disabled={proposeRate.isPending || !rateScope || !rate.from || !rate.to || !rate.value || !rate.effective_from}
                      onClick={() => proposeRate.mutate()}
                    >
                      {proposeRate.isPending ? 'Proposing…' : 'Propose rate'}
                    </Button>
                  </div>
                </CardContent>
              </Card>
            </PermissionGate>

            <Card>
              <CardHeader><CardTitle className="text-base">Rate register</CardTitle></CardHeader>
              <CardContent className="overflow-x-auto">
                {rates.isLoading ? (
                  <div className="flex items-center gap-2 py-6 text-muted-foreground"><Loader2 className="h-4 w-4 animate-spin" />Loading…</div>
                ) : (rates.data ?? []).length === 0 ? (
                  <p className="py-6 text-sm text-muted-foreground">No exchange rates have been recorded.</p>
                ) : (
                  <table className="w-full text-sm">
                    <thead>
                      <tr className="border-b text-left text-xs text-muted-foreground">
                        <th className="py-2 pr-3">Applies to</th>
                        <th className="py-2 pr-3">Pair</th>
                        <th className="py-2 pr-3 text-right">Rate</th>
                        <th className="py-2 pr-3">Effective</th>
                        <th className="py-2 pr-3">Regime</th>
                        <th className="py-2 pr-3">Status</th>
                        <th className="py-2 pr-3" />
                      </tr>
                    </thead>
                    <tbody>
                      {(rates.data ?? []).map((r) => (
                        <tr key={r.id} className="border-b hover:bg-muted/30">
                          <td className="py-2 pr-3">{r.regulator_id ? (regulatorNames.get(r.regulator_id) ?? 'Another regulator') : 'All regulators'}</td>
                          <td className="py-2 pr-3 font-mono">{r.from_currency} → {r.to_currency}</td>
                          <td className="py-2 pr-3 text-right font-mono">{r.rate}</td>
                          <td className="py-2 pr-3">
                            {formatDateOnly(r.effective_from)}{r.effective_to ? ` – ${formatDateOnly(r.effective_to)}` : ''}
                          </td>
                          <td className="py-2 pr-3">{r.regime}</td>
                          <td className="py-2 pr-3"><Badge variant="outline">{r.status}</Badge></td>
                          <td className="py-2 pr-3">
                            <PermissionGate module="fee_management" action="edit">
                              <div className="flex justify-end gap-2">
                                {r.status === 'PROPOSED' && (
                                  <>
                                    <Button size="sm" data-rbac="fee_management.edit" onClick={() => decideRate.mutate({ id: r.id, approve: true })}>Approve</Button>
                                    <Button size="sm" variant="outline" data-rbac="fee_management.edit" onClick={() => decideRate.mutate({ id: r.id, approve: false })}>Reject</Button>
                                  </>
                                )}
                                {r.status === 'APPROVED' && (
                                  <Button size="sm" variant="outline" data-rbac="fee_management.edit" onClick={() => supersede.mutate(r.id)}>Supersede</Button>
                                )}
                              </div>
                            </PermissionGate>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                )}
              </CardContent>
            </Card>
          </TabsContent>

          {/* -------------------------------------------------- currencies */}
          <TabsContent value="currencies" className="space-y-4 pt-4">
            <PermissionGate module="fee_management" action="edit">
              <Card>
                <CardHeader><CardTitle className="text-base">Add or update a currency</CardTitle></CardHeader>
                <CardContent className="grid gap-3 sm:grid-cols-4">
                  <div className="space-y-1">
                    <Label>ISO code</Label>
                    <Input maxLength={3} value={master.code} onChange={(e) => setMaster((m) => ({ ...m, code: e.target.value.toUpperCase() }))} />
                  </div>
                  <div className="space-y-1">
                    <Label>Name</Label>
                    <Input value={master.name} onChange={(e) => setMaster((m) => ({ ...m, name: e.target.value }))} />
                  </div>
                  <div className="space-y-1">
                    <Label>Symbol</Label>
                    <Input value={master.symbol} onChange={(e) => setMaster((m) => ({ ...m, symbol: e.target.value }))} />
                  </div>
                  <div className="space-y-1">
                    <Label>Decimals</Label>
                    <Input inputMode="numeric" value={master.precision} onChange={(e) => setMaster((m) => ({ ...m, precision: e.target.value }))} />
                  </div>
                  <div className="flex items-end">
                    <Button data-rbac="fee_management.edit" disabled={master.code.length !== 3 || saveCurrency.isPending} onClick={() => saveCurrency.mutate()}>
                      {saveCurrency.isPending ? 'Saving…' : 'Save currency'}
                    </Button>
                  </div>
                </CardContent>
              </Card>
            </PermissionGate>

            <Card>
              <CardContent className="overflow-x-auto pt-6">
                <table className="w-full text-sm">
                  <thead>
                    <tr className="border-b text-left text-xs text-muted-foreground">
                      <th className="py-2 pr-3">Code</th>
                      <th className="py-2 pr-3">Name</th>
                      <th className="py-2 pr-3">Symbol</th>
                      <th className="py-2 pr-3 text-right">Decimals</th>
                      <th className="py-2 pr-3">Active</th>
                    </tr>
                  </thead>
                  <tbody>
                    {(currencies.data ?? []).map((c) => (
                      <tr key={c.code} className="border-b hover:bg-muted/30">
                        <td className="py-2 pr-3 font-mono font-medium">{c.code}</td>
                        <td className="py-2 pr-3">{c.name ?? '—'}</td>
                        <td className="py-2 pr-3">{c.display_symbol ?? '—'}</td>
                        <td className="py-2 pr-3 text-right font-mono">{c.decimal_precision ?? 2}</td>
                        <td className="py-2 pr-3">
                          <PermissionGate
                            module="fee_management"
                            action="edit"
                            fallback={<Badge variant="outline">{c.is_active ? 'Active' : 'Inactive'}</Badge>}
                          >
                            <Switch
                              data-rbac="fee_management.edit"
                              checked={!!c.is_active}
                              onCheckedChange={() => toggleCurrency.mutate(c)}
                            />
                          </PermissionGate>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </CardContent>
            </Card>
          </TabsContent>

          {/* ------------------------------------------------ configuration */}
          <TabsContent value="configuration" className="pt-4">
            <PermissionGate
              module="fee_management"
              action="edit"
              fallback={<p className="text-sm text-muted-foreground">You do not have authority to change the monetary configuration.</p>}
            >
              <Card>
                <CardHeader><CardTitle className="text-base">Base & reporting currency</CardTitle></CardHeader>
                <CardContent className="grid gap-3 sm:grid-cols-3">
                  <div className="space-y-1 sm:col-span-3">
                    <Label htmlFor="currency-config-scope">Applies to</Label>
                    <Select value={configScope} onValueChange={(v) => { setConfigScope(v); setBase(''); setReporting(''); }}>
                      <SelectTrigger id="currency-config-scope" className="sm:max-w-md"><SelectValue /></SelectTrigger>
                      <SelectContent>
                        <SelectItem value={PLATFORM_DEFAULT}>Platform default</SelectItem>
                        {configRegulators.map((r) => <SelectItem key={r.id} value={r.id}>{r.name}</SelectItem>)}
                      </SelectContent>
                    </Select>
                    {setupState.kind === 'missing' && (
                      <p className="text-sm text-destructive" role="status" data-testid="regulator-currency-missing">
                        This regulator has no currency setup yet. Its institutions cannot start returns until a base
                        and a reporting currency are saved here.
                      </p>
                    )}
                    {setupState.kind === 'own' && (
                      <p className="text-xs text-muted-foreground" data-testid="regulator-currency-own">
                        Current setup: base {setupState.base}, reporting {setupState.reporting}.
                      </p>
                    )}
                    {setupState.kind === 'unknown' && (
                      <p className="text-xs text-muted-foreground">Reading the current setup…</p>
                    )}
                  </div>
                  <div className="space-y-1">
                    <Label>Base currency</Label>
                    <Select value={base} onValueChange={setBase}>
                      <SelectTrigger><SelectValue placeholder={setupState.kind === 'own' ? setupState.base : setupState.kind === 'missing' ? 'Select' : cfg?.base_currency ?? 'Not configured'} /></SelectTrigger>
                      <SelectContent>{activeCodes.map((c) => <SelectItem key={c} value={c}>{c}</SelectItem>)}</SelectContent>
                    </Select>
                  </div>
                  <div className="space-y-1">
                    <Label>Reporting currency</Label>
                    <Select value={reporting} onValueChange={setReporting}>
                      <SelectTrigger><SelectValue placeholder={setupState.kind === 'own' ? setupState.reporting : setupState.kind === 'missing' ? 'Select' : cfg?.reporting_currency ?? 'Not configured'} /></SelectTrigger>
                      <SelectContent>{activeCodes.map((c) => <SelectItem key={c} value={c}>{c}</SelectItem>)}</SelectContent>
                    </Select>
                  </div>
                  <div className="flex items-end">
                    <Button data-rbac="fee_management.edit" disabled={saveConfig.isPending || setupState.kind === 'unknown'} onClick={() => saveConfig.mutate()}>
                      {saveConfig.isPending ? 'Saving…' : setupState.kind === 'missing' ? 'Set up currency' : 'Save configuration'}
                    </Button>
                  </div>
                  <p className="sm:col-span-3 text-xs text-muted-foreground">
                    Changing the reporting currency affects future reporting provenance only. Historical conversions already
                    recorded against a payment are immutable and are never recalculated.
                  </p>
                </CardContent>
              </Card>
            </PermissionGate>
          </TabsContent>
        </Tabs>
      </div>
    </DashboardLayout>
  );
}
