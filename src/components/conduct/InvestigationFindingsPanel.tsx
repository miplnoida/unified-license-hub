/**
 * Findings raised from one conduct investigation. A finding is always raised from its
 * source case (server command `conduct_finding_raise`), so the link is recorded at creation.
 */
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { toast } from 'sonner';
import { supabase } from '@/integrations/supabase/client';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Dialog, DialogContent, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { PermissionGate } from '@/components/auth/PermissionGate';
import { conductFindingRaise } from '@/lib/conductProcessOps';

interface FindingRow { id: string; finding_reference: string | null; title: string; severity: string | null; status: string }

export function InvestigationFindingsPanel({ investigationId }: { investigationId: string }) {
  const qc = useQueryClient();
  const key = ['conduct-investigation-findings', investigationId];
  const { data: rows = [], isLoading, error } = useQuery({
    queryKey: key,
    queryFn: async () => {
      const { data, error } = await (supabase.rpc as any)('conduct_finding_register', {
        _statuses: ['draft', 'under_analysis', 'awaiting_entity_response', 'response_received', 'confirmed', 'dismissed', 'remediation_required', 'closed'],
        _investigation_id: investigationId,
      });
      if (error) throw new Error(error.message);
      return (data ?? []) as FindingRow[];
    },
  });

  const [open, setOpen] = useState(false);
  const [title, setTitle] = useState('');
  const [description, setDescription] = useState('');
  const [legalBasis, setLegalBasis] = useState('');
  const [severity, setSeverity] = useState('medium');
  const [saving, setSaving] = useState(false);
  const valid = title.trim().length >= 5 && description.trim().length >= 20;

  const submit = async () => {
    setSaving(true);
    try {
      await conductFindingRaise({
        source_type: 'conduct_investigation', source_id: investigationId,
        title: title.trim(), description: description.trim(), severity,
        legal_basis: legalBasis.trim() || null,
      });
      toast.success('Finding raised');
      setOpen(false); setTitle(''); setDescription(''); setLegalBasis(''); setSeverity('medium');
      qc.invalidateQueries({ queryKey: key });
    } catch (e) {
      toast.error(e instanceof Error ? e.message : 'The finding could not be raised.');
    } finally {
      setSaving(false);
    }
  };

  return (
    <Card className="mb-4" data-testid="investigation-findings">
      <CardHeader className="flex flex-row items-center justify-between">
        <CardTitle className="text-base">Findings from this investigation</CardTitle>
        <PermissionGate module="market_conduct" action="edit">
          <Button size="sm" data-rbac="market_conduct.edit" onClick={() => setOpen(true)}>Raise finding</Button>
        </PermissionGate>
      </CardHeader>
      <CardContent>
        {isLoading ? <p className="text-sm text-muted-foreground">Loading…</p>
          : error ? <p className="text-sm text-destructive">Findings could not be loaded: {(error as Error).message}</p>
          : rows.length === 0 ? <p className="text-sm text-muted-foreground">No finding has been raised from this investigation.</p>
          : (
            <ul className="space-y-2">
              {rows.map((f) => (
                <li key={f.id} className="flex items-center justify-between gap-3 rounded-md border p-3 text-sm">
                  <div>
                    <Link to={`/conduct/findings/${f.id}`} className="font-medium text-primary hover:underline">
                      {f.finding_reference ?? 'Finding'}
                    </Link>
                    <span className="ml-2">{f.title}</span>
                  </div>
                  <div className="flex items-center gap-2">
                    {f.severity && <Badge variant="outline" className="capitalize">{f.severity}</Badge>}
                    <Badge className="capitalize">{f.status.replace(/_/g, ' ')}</Badge>
                  </div>
                </li>
              ))}
            </ul>
          )}
      </CardContent>

      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent>
          <DialogHeader><DialogTitle>Raise a finding from this investigation</DialogTitle></DialogHeader>
          <div className="space-y-3">
            <div>
              <Label htmlFor="inv-finding-title">Finding title <span className="text-destructive">*</span></Label>
              <Input id="inv-finding-title" value={title} onChange={(e) => setTitle(e.target.value)} />
            </div>
            <div>
              <Label htmlFor="inv-finding-desc">What was found <span className="text-destructive">*</span></Label>
              <Textarea id="inv-finding-desc" rows={3} value={description} onChange={(e) => setDescription(e.target.value)} />
              <p className="mt-1 text-xs text-muted-foreground">At least 20 characters.</p>
            </div>
            <div>
              <Label htmlFor="inv-finding-basis">Legal basis</Label>
              <Input id="inv-finding-basis" value={legalBasis} onChange={(e) => setLegalBasis(e.target.value)} />
            </div>
            <div>
              <Label>Severity</Label>
              <Select value={severity} onValueChange={setSeverity}>
                <SelectTrigger aria-label="Severity"><SelectValue /></SelectTrigger>
                <SelectContent>
                  {['low', 'medium', 'high', 'critical'].map((s) => <SelectItem key={s} value={s} className="capitalize">{s}</SelectItem>)}
                </SelectContent>
              </Select>
            </div>
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setOpen(false)}>Cancel</Button>
            <Button onClick={submit} disabled={!valid || saving}>{saving ? 'Raising…' : 'Raise finding'}</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </Card>
  );
}
