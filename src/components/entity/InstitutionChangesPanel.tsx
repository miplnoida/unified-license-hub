/**
 * My Institution → Changes: the institution's own users propose a change to
 * their record and follow its review. Access and every rule are decided by the
 * server commands; this panel only shows their answers.
 */
import { useMemo, useState } from 'react';
import { Eye } from 'lucide-react';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { ChangeSetSheet } from '@/components/entity-detail/ChangeSetSheet';
import { ProposeChangeCard } from '@/components/entity-detail/ProposeChangeCard';
import {
  useCanProposeEntityChange, useEntityChangeSets, useEntityOwnership, useEntityRegisteredAddress, useRegulatoryRequests,
} from '@/hooks/useWaveB';

const STATUS_LABEL: Record<string, string> = {
  DRAFT: 'Draft', SUBMITTED: 'Submitted', UNDER_REVIEW: 'Under review', RECOMMENDED: 'Under review',
  APPROVED: 'Approved', APPLIED: 'Applied to the record', REJECTED: 'Rejected', WITHDRAWN: 'Withdrawn',
  SUPERSEDED: 'Superseded', CANCELLED: 'Cancelled',
};

export function InstitutionChangesPanel({ entityId, entityName }: { entityId: string; entityName: string }) {
  const { data: address } = useEntityRegisteredAddress(entityId);
  const { data: canPropose = false } = useCanProposeEntityChange(entityId);
  const { data: ownership = [] } = useEntityOwnership(entityId);
  const { data: changeSets = [], isLoading, error } = useEntityChangeSets(entityId);
  const { data: requests = [] } = useRegulatoryRequests(entityId);
  const [open, setOpen] = useState<string | null>(null);

  const ownedOptions = useMemo(() => ownership
    .filter((o) => o.owner_party_id && o.owner_party_kind && o.owner_party_kind !== 'PERSON')
    .map((o) => ({ partyId: o.owner_party_id as string, name: (o.owner_name as string) || 'Recorded owner' })), [ownership]);
  const openRequests = useMemo(() => requests
    .filter((r) => !['CLOSED', 'REJECTED', 'WITHDRAWN'].includes(String(r.status).toUpperCase()))
    .map((r) => ({ id: r.id as string, label: `${r.request_number} – ${r.regulatory_request_types?.label || 'Request'}` })), [requests]);

  return (
    <div className="space-y-4">
      <Card>
        <CardContent className="grid gap-3 p-4 text-sm sm:grid-cols-2">
          <div>
            <p className="text-xs text-muted-foreground">Registered address</p>
            <p className="whitespace-pre-wrap font-medium">{address?.address || 'Not recorded'}</p>
            {address?.address && address?.valid_from && (
              <p className="text-xs text-muted-foreground">Effective from {String(address.valid_from).slice(0, 10)}</p>
            )}
          </div>
          <div>
            <p className="text-xs text-muted-foreground">Recorded owners</p>
            {ownership.length === 0
              ? <p className="font-medium">None recorded</p>
              : ownership.map((o) => (
                <p key={o.id} className="font-medium">
                  {o.owner_name} – {Number(o.economic_interest_percentage ?? 0).toFixed(2)}%
                </p>
              ))}
          </div>
        </CardContent>
      </Card>

      {canPropose && (
        <ProposeChangeCard
          entityId={entityId}
          entityName={entityName}
          currentAddress={address?.address ?? null}
          ownedOptions={ownedOptions}
          openRequests={openRequests}
        />
      )}

      <Card>
        <CardHeader className="pb-3"><CardTitle className="text-base">Changes sent for review</CardTitle></CardHeader>
        <CardContent className="overflow-x-auto p-0">
          <Table>
            <TableHeader><TableRow>
              <TableHead>Reference</TableHead><TableHead>Reason</TableHead><TableHead>Status</TableHead>
              <TableHead>Effective</TableHead><TableHead className="text-right">Details</TableHead>
            </TableRow></TableHeader>
            <TableBody>
              {error && (
                <TableRow><TableCell colSpan={5} className="py-8 text-center text-destructive">
                  Changes could not be loaded. Please try again.
                </TableCell></TableRow>
              )}
              {!error && !isLoading && changeSets.length === 0 && (
                <TableRow><TableCell colSpan={5} className="py-8 text-center text-muted-foreground">No changes have been proposed.</TableCell></TableRow>
              )}
              {changeSets.map((c) => (
                <TableRow key={c.id}>
                  <TableCell className="font-mono text-xs">{c.change_set_number}</TableCell>
                  <TableCell className="max-w-[320px] truncate text-xs">{c.summary || '—'}</TableCell>
                  <TableCell>
                    <Badge variant="outline" className="text-xs">{STATUS_LABEL[String(c.status).toUpperCase()] || c.status}</Badge>
                    {String(c.status).toUpperCase() === 'REJECTED' && c.rejection_reason && (
                      <p className="mt-1 text-xs text-muted-foreground">{c.rejection_reason}</p>
                    )}
                  </TableCell>
                  <TableCell className="text-xs">{c.effective_date || '—'}</TableCell>
                  <TableCell className="text-right">
                    <Button size="sm" variant="ghost" aria-label={`View ${c.change_set_number}`} onClick={() => setOpen(c.id)}>
                      <Eye className="h-4 w-4" />
                    </Button>
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </CardContent>
      </Card>
      <ChangeSetSheet id={open} onClose={() => setOpen(null)} />
    </div>
  );
}

export default InstitutionChangesPanel;
