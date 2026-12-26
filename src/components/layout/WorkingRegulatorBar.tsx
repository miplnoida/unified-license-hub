import { useEffect, useMemo } from 'react';
import { Building2 } from 'lucide-react';
import { useRegulator } from '@/contexts/RegulatorContext';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Button } from '@/components/ui/button';

/**
 * Shows the regulator a configuration screen is working with and lets the admin
 * change it. Only regulators the admin may manage are offered. The server still
 * decides every save.
 */
export function WorkingRegulatorBar({ module, note }: { module: string; note?: string }) {
  const {
    activeRegulatorId, managedRegulatorsFor, managedReady, setActiveRegulator,
    regulators, loadError, retryLoad,
  } = useRegulator();
  const managedRegulators = useMemo(
    () => (managedReady && managedRegulatorsFor ? managedRegulatorsFor(module) : []),
    [managedReady, managedRegulatorsFor, module],
  );

  // The regulator in use must be one this admin may manage on this screen.
  useEffect(() => {
    if (!managedReady || managedRegulators.length === 0) return;
    if (!managedRegulators.some(r => r.id === activeRegulatorId)) setActiveRegulator(managedRegulators[0].id);
  }, [managedReady, managedRegulators, activeRegulatorId, setActiveRegulator]);

  if (loadError) {
    return (
      <div role="alert" className="mb-4 flex flex-wrap items-center gap-3 rounded-md border border-destructive/30 bg-destructive/5 px-3 py-2 text-sm">
        <Building2 className="h-4 w-4 text-destructive" aria-hidden />
        <span>Unable to load regulator access.</span>
        <Button type="button" variant="outline" size="sm" onClick={retryLoad}>Retry</Button>
      </div>
    );
  }

  if (!managedReady) return null;

  return (
    <div
      data-testid="working-regulator-bar"
      className="mb-4 flex flex-wrap items-center gap-3 rounded-md border bg-muted/40 px-3 py-2 text-sm"
    >
      <Building2 className="h-4 w-4 text-primary" aria-hidden />
      <span id="working-regulator-label" className="font-medium">Working regulator</span>
      {managedRegulators.length === 0 ? (
        <span className="text-muted-foreground" data-testid="working-regulator-none">
          {regulators.length === 0
            ? 'No active regulators are available.'
            : 'Your account is not authorised to manage configuration for any regulator, so nothing can be saved here.'}
        </span>
      ) : managedRegulators.length === 1 ? (
        <span data-testid="working-regulator-fixed">{managedRegulators[0].name}</span>
      ) : (
        <Select value={activeRegulatorId || 'none'} onValueChange={(v) => v !== 'none' && setActiveRegulator(v)}>
          <SelectTrigger className="h-8 w-80 bg-background" aria-labelledby="working-regulator-label">
            <SelectValue placeholder="Select regulator" />
          </SelectTrigger>
          <SelectContent>
            {managedRegulators.map(r => (
              <SelectItem key={r.id} value={r.id}>{r.name}</SelectItem>
            ))}
          </SelectContent>
        </Select>
      )}
      <span className="text-xs text-muted-foreground">
        {note ?? 'Lists and new records on this screen belong to this regulator.'}
      </span>
    </div>
  );
}
