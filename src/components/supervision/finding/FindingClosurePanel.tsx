/**
 * Closure readiness and finding lifecycle.
 *
 * Readiness is computed from EVERY required corrective action, mirroring the
 * database guards; blockers are always named on screen rather than hidden in a
 * failed toast. The database remains the final authority — this panel only
 * refuses to offer an action the platform would reject.
 */
import { useAuth } from '@/contexts/AuthContext';
import { useCan } from '@/hooks/useCan';
import { useState } from 'react';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import {
  Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle,
} from '@/components/ui/dialog';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { AlertTriangle, Check, X } from 'lucide-react';
import { toast } from 'sonner';
import {
  closureReadiness, useAssignFindingOwner, useFindingLifecycle, useFindingOwnerCandidates, type SupervisoryFindingModel,
} from '@/hooks/useSupervisoryFinding';
import { AMBER, EMERALD, RED, titleCase } from '@/lib/amlLabels';

/** Mirrors the governed transition table in `supervisory_finding_lifecycle`. */
const NEXT_STATUSES: Record<string, string[]> = {
  DRAFT: ['REVIEW', 'WITHDRAWN'],
  REVIEW: ['ISSUED', 'DRAFT', 'WITHDRAWN'],
  ISSUED: ['MANAGEMENT_RESPONSE', 'REMEDIATION_REQUIRED', 'WITHDRAWN', 'SUPERSEDED'],
  MANAGEMENT_RESPONSE: ['REMEDIATION_REQUIRED', 'CLOSED', 'WITHDRAWN'],
  REMEDIATION_REQUIRED: ['VALIDATION', 'CLOSED'],
  VALIDATION: ['CLOSED', 'REMEDIATION_REQUIRED'],
  CLOSED: ['REOPENED'],
  REOPENED: ['REMEDIATION_REQUIRED', 'VALIDATION'],
};

const LABEL: Record<string, string> = {
  REVIEW: 'Send for review',
  ISSUED: 'Issue to the entity',
  DRAFT: 'Return to draft',
  MANAGEMENT_RESPONSE: 'Await management response',
  REMEDIATION_REQUIRED: 'Require remediation',
  VALIDATION: 'Move to validation',
  CLOSED: 'Close finding',
  REOPENED: 'Reopen finding',
  WITHDRAWN: 'Withdraw finding',
  SUPERSEDED: 'Supersede finding',
};

export function FindingClosurePanel({ model, canManage }: { model: SupervisoryFindingModel; canManage: boolean }) {
  const findingId = model.finding.id as string;
  const status = String(model.finding.status ?? '').toUpperCase();
  const lifecycle = useFindingLifecycle(findingId);
  const readiness = closureReadiness(model);

  const isAml = ['AML_CFT', 'AML'].includes(String(model.finding.domain_code ?? '').toUpperCase());
  const open = !['CLOSED', 'WITHDRAWN', 'SUPERSEDED'].includes(status);
  const candidates = useFindingOwnerCandidates(findingId, canManage && !isAml && open);
  const assignOwner = useAssignFindingOwner(findingId);
  const [ownerPick, setOwnerPick] = useState<string>('none');
  const assign = async () => {
    if (ownerPick === 'none') return;
    try {
      await assignOwner.mutateAsync({ ownerId: ownerPick });
      toast.success('Responsible officer assigned');
      setOwnerPick('none');
    } catch (e: any) {
      toast.error(String(e?.message ?? '').startsWith('owner_not_eligible')
        ? 'This officer cannot be made responsible: they must be able to issue findings and be responsible for this institution.'
        : (e?.message ?? 'The responsible officer could not be assigned'));
    }
  };

  const [target, setTarget] = useState<string | null>(null);
  const [rationale, setRationale] = useState('');

  // Issue and closure belong to an independent officer: the server refuses the officer who raised the finding.
  const { user } = useAuth();
  const isAuthor = !!user?.id && model.finding.created_by === user.id;
  // Issue, closure, withdrawal, supersession and reopening need the decision authority the server enforces.
  const decidePrudential = useCan('prudential_supervision', 'initiate_supervisory_action');
  const decideSpine = useCan('supervisory_spine', 'approve');
  const decideAml = useCan('aml_supervision', 'approve');
  const decideConduct = useCan('market_conduct', 'approve');
  const canDecide = decidePrudential || decideSpine || decideAml || decideConduct;
  const DECISIONS = ['ISSUED', 'CLOSED', 'WITHDRAWN', 'SUPERSEDED', 'REOPENED'];
  const options = (NEXT_STATUSES[status] ?? [])
    .filter((s) => s !== 'CLOSED' || readiness.eligible)
    .filter((s) => canDecide || !DECISIONS.includes(s))
    .filter((s) => !(isAuthor && (s === 'ISSUED' || s === 'CLOSED')));
  const independentStepWithheld = isAuthor && (NEXT_STATUSES[status] ?? []).some((s) => s === 'ISSUED' || s === 'CLOSED');

  const submit = async () => {
    if (!target) return;
    try {
      await lifecycle.mutateAsync({ toStatus: target, rationale });
      toast.success(`Finding moved to ${titleCase(target)}`);
      setTarget(null); setRationale('');
    } catch (e: any) {
      toast.error(e?.message ?? 'The platform refused this transition');
    }
  };

  return (
    <Card>
      <CardHeader className="pb-3">
        <CardTitle className="text-base">Closure readiness</CardTitle>
      </CardHeader>
      <CardContent className="space-y-3">
        <ul className="space-y-1.5 text-sm">
          {readiness.checks.map((c, i) => (
            <li key={i} className="flex items-start gap-2">
              {c.ok
                ? <Check className="mt-0.5 h-4 w-4 shrink-0 text-emerald-600" />
                : <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-amber-600" />}
              <span>
                {c.label}
                {c.detail ? <span className="block text-xs text-muted-foreground">{c.detail}</span> : null}
              </span>
            </li>
          ))}
        </ul>

        {['CLOSED', 'WITHDRAWN', 'SUPERSEDED'].includes(status) ? (
          <Badge variant="outline" className={EMERALD}>{titleCase(status)}</Badge>
        ) : readiness.eligible ? (
          <Badge variant="outline" className={EMERALD}>This finding may now be closed</Badge>
        ) : (
          <div className={`rounded-md border p-3 text-sm ${AMBER}`}>
            <p className="font-semibold">Cannot close finding</p>
            <ul className="mt-1 list-disc space-y-0.5 pl-5 text-xs">
              {readiness.blockers.map((b, i) => <li key={i}>{b}</li>)}
            </ul>
          </div>
        )}

        {canManage && !isAml && open ? (
          <div className="space-y-2 border-t pt-3" data-testid="finding-owner">
            <p className="text-sm">
              <span className="text-muted-foreground">Responsible officer: </span>
              <span className="font-medium">{model.ownerName ?? 'Not assigned'}</span>
            </p>
            <p className="text-xs text-muted-foreground">
              The responsible officer reviews and issues the finding. A confidential finding is readable only by its author and this officer.
            </p>
            <div className="flex flex-wrap items-end gap-2">
              <div className="min-w-[240px]">
                <Label htmlFor="finding_owner">Assign responsible officer</Label>
                <Select value={ownerPick} onValueChange={setOwnerPick}>
                  <SelectTrigger id="finding_owner"><SelectValue /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value="none">Select an officer</SelectItem>
                    {(candidates.data ?? []).map((c) => <SelectItem key={c.user_id} value={c.user_id}>{c.full_name}</SelectItem>)}
                  </SelectContent>
                </Select>
              </div>
              <Button data-rbac="supervisory_spine.edit" size="sm" variant="outline" disabled={ownerPick === 'none' || assignOwner.isPending} onClick={assign}>Assign</Button>
            </div>
          </div>
        ) : null}

        {canManage && options.length > 0 ? (
          <div className="flex flex-wrap gap-2 border-t pt-3">
            {options.map((s) => (
              <Button
                key={s}
                size="sm"
                variant={s === 'CLOSED' ? 'default' : s === 'WITHDRAWN' || s === 'SUPERSEDED' ? 'outline' : 'secondary'}
                onClick={() => { setTarget(s); setRationale(''); }}
              >
                {s === 'WITHDRAWN' || s === 'SUPERSEDED' ? <X className="mr-1.5 h-3.5 w-3.5" /> : null}
                {LABEL[s] ?? titleCase(s)}
              </Button>
            ))}
          </div>
        ) : null}

        {canManage && independentStepWithheld ? (
          <p className={`rounded-md border p-2 text-xs ${AMBER}`} data-testid="finding-independent-note">
            You raised this finding, so you cannot issue or close it. An independent officer must take that decision.
          </p>
        ) : null}

        {!readiness.eligible && canManage && (NEXT_STATUSES[status] ?? []).includes('CLOSED') ? (
          <p className={`rounded-md border p-2 text-xs ${RED}`}>
            Close finding is unavailable until the outstanding conditions above are satisfied.
          </p>
        ) : null}

        <Dialog open={!!target} onOpenChange={(o) => (o ? null : setTarget(null))}>
          <DialogContent>
            <DialogHeader>
              <DialogTitle>{target ? LABEL[target] ?? titleCase(target) : ''}</DialogTitle>
              <DialogDescription>
                Regulatory history is preserved: findings are withdrawn, superseded, closed or reopened — never deleted.
              </DialogDescription>
            </DialogHeader>
            <div>
              <Label>Decision rationale</Label>
              <Textarea rows={4} value={rationale} onChange={(e) => setRationale(e.target.value)} />
              <p className="mt-1 text-xs text-muted-foreground">
                At least 10 characters are required for issue, closure, withdrawal, supersession and reopening.
              </p>
            </div>
            <DialogFooter>
              <Button variant="ghost" onClick={() => setTarget(null)}>Cancel</Button>
              <Button data-rbac="supervisory_spine.edit" disabled={rationale.trim().length < 10 || lifecycle.isPending} onClick={submit}>Record decision</Button>
            </DialogFooter>
          </DialogContent>
        </Dialog>
      </CardContent>
    </Card>
  );
}
