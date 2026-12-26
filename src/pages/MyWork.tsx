import { useMemo, useRef, useState } from 'react';
import { useWebMCP } from 'use-webmcp-tool';
import { Link } from 'react-router-dom';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Skeleton } from '@/components/ui/skeleton';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { AlertCircle, ArrowRight, Inbox, UserPlus } from 'lucide-react';
import { useQuery } from '@tanstack/react-query';
import { useAuth } from '@/contexts/AuthContext';
import { fetchProfileNames } from '@/lib/profileNames';
import { AssignWorkDialog } from '@/components/work/AssignWorkDialog';
import { formatDate } from '@/lib/datetime';
import {
  WORK_SCOPES,
  WORK_SCOPE_LABELS,
  useSupervisoryWorkQueue,
  type SupervisoryWorkItem,
  type WorkScope,
} from '@/hooks/useSupervisoryWork';

/**
 * My Work (EPIC 4).
 *
 * My Work is now a filter over the single canonical enterprise work model
 * (`supervisory_work_item`), not a queue of its own. Scopes — My Work, My Team,
 * Unassigned, Due Soon, Overdue, High Priority, Awaiting My Approval — are all
 * served by the governed `supervisory_work_queue` read model, which derives
 * every row from the authoritative record. Nothing is copied into a generic
 * work table and no state is recomputed here; each row links straight back to
 * the workspace that owns the decision.
 */
const DOMAIN_OPTIONS = [
  { value: 'all', label: 'All domains' },
  { value: 'PRUDENTIAL', label: 'Prudential' },
  { value: 'AML_CFT', label: 'AML/CFT' },
  { value: 'MARKET_CONDUCT', label: 'Market conduct' },
  { value: 'OPERATIONAL_RESILIENCE', label: 'Operational resilience' },
  { value: 'GOVERNANCE', label: 'Governance' },
  { value: 'CROSS_DOMAIN', label: 'Cross-domain' },
];

const PRIORITY_TONE: Record<string, string> = {
  CRITICAL: 'border-destructive/40 text-destructive',
  HIGH: 'border-destructive/30 text-destructive',
  MEDIUM: 'border-border text-foreground',
  LOW: 'border-border text-muted-foreground',
  ROUTINE: 'border-border text-muted-foreground',
};

const stateLabel = (item: SupervisoryWorkItem) =>
  item.work_state
    .split('_')
    .map((part) => part.charAt(0) + part.slice(1).toLowerCase())
    .join(' ');

export default function MyWork() {
  const [scope, setScope] = useState<WorkScope>('MY_WORK');
  const [domain, setDomain] = useState<string>('all');
  const [workType, setWorkType] = useState<string>('all');

  const { data, isLoading, error } = useSupervisoryWorkQueue({
    scope,
    domain: domain === 'all' ? null : domain,
    workType: workType === 'all' ? null : workType,
  });

  const items = useMemo(() => data?.items ?? [], [data?.items]);
  // Lets an assistant in the user's own browser read the list that is on screen; it changes nothing.
  useWebMCP({
    name: 'read_my_work_list',
    description: 'Read the work items currently listed on the My Work screen (reference, type, institution, state, due date). Does not change the view or any record.',
    inputSchema: { type: 'object', properties: {}, additionalProperties: false },
    annotations: { readOnlyHint: true, untrustedContentHint: true },
    async execute() {
      if (error) throw new Error('The work list could not be loaded.');
      if (isLoading) return 'The work list is still loading; try again in a moment.';
      if (items.length === 0) return `No work items under "${WORK_SCOPE_LABELS[scope]}".`;
      const lines = items.slice(0, 50).map((i) =>
        `${i.reference ?? i.work_type_label} | ${i.work_type_label} | ${i.entity_name ?? '-'} | ${i.work_state} | due ${i.due_date ?? '-'}${i.is_overdue ? ' (overdue)' : ''}`);
      return `${WORK_SCOPE_LABELS[scope]}: ${items.length} item(s)${items.length > 50 ? ', first 50 shown' : ''}\n${lines.join('\n')}`;
    },
  });
  const { user } = useAuth();
  const currentUserId = user?.id ?? null;
  const [assignTarget, setAssignTarget] = useState<SupervisoryWorkItem | null>(null);
  const assignTriggerRef = useRef<HTMLButtonElement | null>(null);
  const ownerIds = useMemo(
    () => Array.from(new Set(items.map((i) => i.effective_owner_id).filter(Boolean) as string[])).sort(),
    [items],
  );
  const { data: ownerNames } = useQuery({
    queryKey: ['my-work-owner-names', ownerIds],
    enabled: ownerIds.length > 0,
    staleTime: 300_000,
    queryFn: async () => {
      const { data: rows, error: nameError } = await fetchProfileNames(ownerIds);
      if (nameError) throw new Error(nameError.message);
      return new Map(rows.map((r) => [r.id, r.full_name || r.email || 'Staff member']));
    },
  });
  const ownerLabel = (item: SupervisoryWorkItem) =>
    !item.effective_owner_id
      ? (item.effective_team_id ? 'Team' : 'Unassigned')
      : item.effective_owner_id === currentUserId ? 'Me' : ownerNames?.get(item.effective_owner_id) ?? 'Staff member';
  const counts = data?.counts ?? {};

  const workTypeOptions = useMemo(() => {
    const seen = new Map<string, string>();
    items.forEach((item) => seen.set(item.work_type, item.work_type_label));
    return Array.from(seen.entries()).sort((a, b) => a[1].localeCompare(b[1]));
  }, [items]);

  return (
    <div className="space-y-4">
      <div>
        <h1 className="text-2xl font-semibold">My Work</h1>
        <p className="max-w-3xl text-sm text-muted-foreground">
          One enterprise work list, derived live from the supervisory record that owns each decision.
          Switch scope to see your team's work, unassigned work, what is due or overdue, and what is
          waiting on your approval.
        </p>
      </div>

      <div className="flex flex-wrap items-center gap-2">
        {WORK_SCOPES.map((s) => (
          <Button
            key={s}
            size="sm"
            variant={scope === s ? 'default' : 'outline'}
            onClick={() => setScope(s)}
          >
            {WORK_SCOPE_LABELS[s]}
            <Badge variant="secondary" className="ml-1.5">
              {counts[s] ?? 0}
            </Badge>
          </Button>
        ))}
      </div>

      <div className="flex flex-wrap items-center gap-2">
        <Select value={domain} onValueChange={setDomain}>
          <SelectTrigger className="w-[220px]">
            <SelectValue placeholder="Domain" />
          </SelectTrigger>
          <SelectContent>
            {DOMAIN_OPTIONS.map((o) => (
              <SelectItem key={o.value} value={o.value}>
                {o.label}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
        <Select value={workType} onValueChange={setWorkType}>
          <SelectTrigger className="w-[260px]">
            <SelectValue placeholder="Work type" />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="all">All work types</SelectItem>
            {workTypeOptions.map(([code, label]) => (
              <SelectItem key={code} value={code}>
                {label}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>

      {isLoading && <Skeleton className="h-64 w-full" />}

      {error && (
        <Card>
          <CardContent className="flex items-center gap-2 py-4 text-sm text-destructive">
            <AlertCircle className="h-4 w-4" /> {'The work list could not be loaded. Refresh the page; if it continues, your role may not include supervisory work.'}
          </CardContent>
        </Card>
      )}

      {data && (
        <Card>
          <CardHeader className="pb-2">
            <CardTitle className="text-sm font-semibold">
              {WORK_SCOPE_LABELS[scope]} — {items.length} item{items.length === 1 ? '' : 's'}
            </CardTitle>
            {domain === 'all' && workType === 'all' && (counts[scope] ?? 0) > items.length && (
              <p className="text-xs text-muted-foreground">
                Showing the {items.length} most urgent of {counts[scope]}. Use the domain filter to narrow the list.
              </p>
            )}
          </CardHeader>
          <CardContent className="pt-0">
            {items.length === 0 ? (
              <div className="flex flex-col items-center gap-2 py-10 text-center">
                <Inbox className="h-8 w-8 text-muted-foreground" />
                <p className="text-sm text-muted-foreground">
                  No supervisory work matches this scope right now.
                </p>
              </div>
            ) : (
              <div className="overflow-x-auto">
                <Table>
                  <TableHeader>
                    <TableRow>
                      <TableHead>Work</TableHead>
                      <TableHead className="whitespace-nowrap">Work type</TableHead>
                      <TableHead className="whitespace-nowrap">Entity</TableHead>
                      <TableHead className="whitespace-nowrap">Domain</TableHead>
                      <TableHead className="whitespace-nowrap">State</TableHead>
                      <TableHead className="whitespace-nowrap">Priority</TableHead>
                      <TableHead className="whitespace-nowrap">Due</TableHead>
                      <TableHead className="whitespace-nowrap">Owner</TableHead>
                      <TableHead className="w-28" />
                    </TableRow>
                  </TableHeader>
                  <TableBody>
                    {items.map((item) => (
                      <TableRow key={item.work_key}>
                        <TableCell className="min-w-[240px]">
                          <span className="block font-medium">{item.title || 'Untitled'}</span>
                          {item.reference && (
                            <span className="block font-mono text-xs text-muted-foreground">
                              {item.reference}
                            </span>
                          )}
                        </TableCell>
                        <TableCell className="whitespace-nowrap text-sm">
                          {item.work_type_label}
                          {item.decision_point && (
                            <Badge variant="outline" className="ml-1.5 text-[10px]">
                              Decision
                            </Badge>
                          )}
                        </TableCell>
                        <TableCell className="whitespace-nowrap text-sm">
                          {item.entity_id ? (
                            <Link className="underline-offset-2 hover:underline" to={`/entities/${item.entity_id}`}>
                              {item.entity_name || 'Entity'}
                            </Link>
                          ) : (
                            '—'
                          )}
                        </TableCell>
                        <TableCell className="whitespace-nowrap text-xs font-mono">
                          {item.domain_code || '—'}
                        </TableCell>
                        <TableCell className="whitespace-nowrap text-sm">{stateLabel(item)}</TableCell>
                        <TableCell className="whitespace-nowrap text-sm">
                          <Badge variant="outline" className={PRIORITY_TONE[item.priority] ?? ''}>
                            {item.priority}
                          </Badge>
                        </TableCell>
                        <TableCell className="whitespace-nowrap text-sm">
                          {item.due_date ? (
                            <span className={item.is_overdue ? 'font-medium text-destructive' : undefined}>
                              {formatDate(item.due_date)}
                            </span>
                          ) : (
                            '—'
                          )}
                        </TableCell>
                        <TableCell className="whitespace-nowrap text-sm">{ownerLabel(item)}</TableCell>
                        <TableCell className="whitespace-nowrap">
                          <Button size="sm" variant="ghost" aria-label="Assign item" data-rbac="supervisory_spine.assign"
                            onClick={(e) => { assignTriggerRef.current = e.currentTarget; setAssignTarget(item); }}>
                            <UserPlus className="h-4 w-4" />
                          </Button>
                          <Button asChild size="sm" variant="ghost">
                            <Link to={item.route} aria-label="Open item">
                              <ArrowRight className="h-4 w-4" />
                            </Link>
                          </Button>
                        </TableCell>
                      </TableRow>
                    ))}
                  </TableBody>
                </Table>
              </div>
            )}
          </CardContent>
        </Card>
      )}
      <AssignWorkDialog item={assignTarget} currentUserId={currentUserId} onClose={() => setAssignTarget(null)} returnFocusTo={assignTriggerRef} />
    </div>
  );
}
