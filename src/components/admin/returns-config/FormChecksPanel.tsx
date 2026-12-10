/**
 * RET-07 — Form checks: the financial checks `returns_validate_filing` enforces at submission
 * (`return_form_validation_rules`). Writes go only through `returns_save_form_check` /
 * `returns_set_form_check_active`, which validate the fields and audit every change.
 */
import { useMemo, useState } from 'react';
import { Card, CardContent } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Switch } from '@/components/ui/switch';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Loader2, Plus } from 'lucide-react';
import { toast } from '@/hooks/use-toast';
import { ReasonDialog, type ReasonDialogRequest } from '@/components/governance/ReasonDialog';
import {
  useFormChecks, useFormFieldKeys, useFormTemplateOptions, useWaveCConfigMutations, type FormCheck,
} from '@/hooks/useWaveCConfig';

const empty = {
  id: null as string | null, form_template_id: '', rule_code: '', label: '', message_template:
    '{lhs} does not equal the sum of its parts {rhs} (difference {diff})',
  lhs_field: '', rhs_text: '', tolerance: '0.01', severity: 'ERROR' as 'ERROR' | 'WARNING',
  is_blocking: true, is_active: true,
};

export function FormChecksPanel({ canWrite }: Readonly<{ canWrite: boolean }>) {
  const { data: checks = [], isLoading } = useFormChecks();
  const { data: templates = [] } = useFormTemplateOptions();
  const { saveFormCheck, setFormCheckActive } = useWaveCConfigMutations();
  const [form, setForm] = useState(empty);
  const [open, setOpen] = useState(false);
  const [reason, setReason] = useState<ReasonDialogRequest | null>(null);
  const { data: fieldKeys = [] } = useFormFieldKeys(form.form_template_id || null);
  const templateName = useMemo(() => new Map(templates.map((t) => [t.id, t.name])), [templates]);

  const edit = (c?: FormCheck) => {
    setForm(c ? {
      id: c.id, form_template_id: c.form_template_id, rule_code: c.rule_code, label: c.label,
      message_template: c.message_template, lhs_field: c.lhs_field, rhs_text: c.rhs_fields.join(', '),
      tolerance: String(c.tolerance), severity: c.severity, is_blocking: c.is_blocking, is_active: c.is_active,
    } : empty);
    setOpen(true);
  };

  const save = async () => {
    try {
      await saveFormCheck.mutateAsync({
        id: form.id, form_template_id: form.form_template_id, rule_code: form.rule_code, label: form.label,
        message_template: form.message_template, lhs_field: form.lhs_field.trim(),
        rhs_fields: form.rhs_text.split(',').map((s) => s.trim()).filter(Boolean),
        tolerance: Number(form.tolerance), severity: form.severity,
        is_blocking: form.severity === 'ERROR' && form.is_blocking, is_active: form.is_active,
      });
      toast({ title: 'Form check saved' });
      setOpen(false);
    } catch (e) {
      toast({ title: 'Could not save the check', description: e instanceof Error ? e.message : String(e), variant: 'destructive' });
    }
  };

  const toggle = (c: FormCheck) => setReason({
    title: c.is_active ? `Switch off check ${c.rule_code}` : `Switch on check ${c.rule_code}`,
    description: c.is_active
      ? 'Returns validated after this will no longer be checked against this rule.'
      : 'Returns validated after this will be checked against this rule.',
    confirmLabel: c.is_active ? 'Switch off' : 'Switch on',
    destructive: c.is_active,
    onConfirm: (r) => setFormCheckActive.mutateAsync({ id: c.id, isActive: !c.is_active, reason: r }),
  });

  return (
    <div className="space-y-3">
      <div className="flex items-center justify-between gap-4">
        <p className="text-sm text-muted-foreground">
          Checks run when a return is validated and submitted. A blocking error stops submission; a warning is shown only.
        </p>
        {canWrite && (
          <Button data-rbac="returns_management.manage_config" size="sm" onClick={() => edit()}>
            <Plus className="mr-1 h-4 w-4" />New check
          </Button>
        )}
      </div>
      <Card><CardContent className="overflow-x-auto p-0">
        {isLoading ? <Loader2 className="m-4 h-4 w-4 animate-spin" /> : (
          <Table>
            <TableHeader><TableRow>
              <TableHead>Code</TableHead><TableHead>Name</TableHead><TableHead>Form</TableHead>
              <TableHead>Rule</TableHead><TableHead>Severity</TableHead><TableHead>Status</TableHead>
              {canWrite && <TableHead className="text-right">Action</TableHead>}
            </TableRow></TableHeader>
            <TableBody>
              {checks.length === 0 ? (
                <TableRow><TableCell colSpan={7} className="py-8 text-center text-muted-foreground">No form checks configured</TableCell></TableRow>
              ) : checks.map((c) => (
                <TableRow key={c.id}>
                  <TableCell className="font-mono text-xs">{c.rule_code}</TableCell>
                  <TableCell>{c.label}</TableCell>
                  <TableCell>{templateName.get(c.form_template_id) ?? '—'}</TableCell>
                  <TableCell className="font-mono text-xs">{c.expression} (± {c.tolerance})</TableCell>
                  <TableCell><Badge variant="outline">{c.severity}{c.is_blocking ? ' · blocks' : ''}</Badge></TableCell>
                  <TableCell><Badge variant="outline">{c.is_active ? 'Active' : 'Off'}</Badge></TableCell>
                  {canWrite && (
                    <TableCell className="space-x-1 whitespace-nowrap text-right">
                      <Button data-rbac="returns_management.manage_config" size="sm" variant="ghost" onClick={() => edit(c)}>Edit</Button>
                      <Button data-rbac="returns_management.manage_config" size="sm" variant="outline" onClick={() => toggle(c)}>{c.is_active ? 'Switch off' : 'Switch on'}</Button>
                    </TableCell>
                  )}
                </TableRow>
              ))}
            </TableBody>
          </Table>
        )}
      </CardContent></Card>

      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent className="max-w-lg">
          <DialogHeader>
            <DialogTitle>{form.id ? 'Edit form check' : 'New form check'}</DialogTitle>
            <DialogDescription>The total field must equal the sum of the part fields, within the tolerance.</DialogDescription>
          </DialogHeader>
          <div className="grid gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="fc-form">Form</Label>
              <Select value={form.form_template_id} onValueChange={(v) => setForm({ ...form, form_template_id: v })}>
                <SelectTrigger id="fc-form"><SelectValue placeholder="Choose a form" /></SelectTrigger>
                <SelectContent>{templates.map((t) => <SelectItem key={t.id} value={t.id}>{t.name}</SelectItem>)}</SelectContent>
              </Select>
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1.5"><Label htmlFor="fc-code">Code</Label>
                <Input id="fc-code" value={form.rule_code} onChange={(e) => setForm({ ...form, rule_code: e.target.value.toUpperCase() })} /></div>
              <div className="space-y-1.5"><Label htmlFor="fc-tol">Tolerance</Label>
                <Input id="fc-tol" type="number" min="0" step="0.01" value={form.tolerance} onChange={(e) => setForm({ ...form, tolerance: e.target.value })} /></div>
            </div>
            <div className="space-y-1.5"><Label htmlFor="fc-label">Name</Label>
              <Input id="fc-label" value={form.label} onChange={(e) => setForm({ ...form, label: e.target.value })} /></div>
            <div className="space-y-1.5"><Label htmlFor="fc-lhs">Total field</Label>
              <Input id="fc-lhs" list="fc-fields" value={form.lhs_field} onChange={(e) => setForm({ ...form, lhs_field: e.target.value })} /></div>
            <div className="space-y-1.5"><Label htmlFor="fc-rhs">Part fields (comma-separated)</Label>
              <Input id="fc-rhs" value={form.rhs_text} onChange={(e) => setForm({ ...form, rhs_text: e.target.value })} />
              {fieldKeys.length > 0 && <p className="text-xs text-muted-foreground">Fields on this form: {fieldKeys.join(', ')}</p>}
              <datalist id="fc-fields">{fieldKeys.map((k) => <option key={k} value={k} />)}</datalist>
            </div>
            <div className="space-y-1.5"><Label htmlFor="fc-msg">Message shown to the filer</Label>
              <Textarea id="fc-msg" rows={2} value={form.message_template} onChange={(e) => setForm({ ...form, message_template: e.target.value })} />
              <p className="text-xs text-muted-foreground">{'{lhs}'}, {'{rhs}'} and {'{diff}'} are replaced with the reported amounts.</p></div>
            <div className="flex flex-wrap items-center gap-4">
              <Select value={form.severity} onValueChange={(v: 'ERROR' | 'WARNING') => setForm({ ...form, severity: v, is_blocking: v === 'ERROR' && form.is_blocking })}>
                <SelectTrigger className="w-36" aria-label="Severity"><SelectValue /></SelectTrigger>
                <SelectContent><SelectItem value="ERROR">Error</SelectItem><SelectItem value="WARNING">Warning</SelectItem></SelectContent>
              </Select>
              <label className="flex items-center gap-2 text-sm"><Switch checked={form.is_blocking} disabled={form.severity === 'WARNING'}
                onCheckedChange={(v) => setForm({ ...form, is_blocking: v })} />Blocks submission</label>
              <label className="flex items-center gap-2 text-sm"><Switch checked={form.is_active}
                onCheckedChange={(v) => setForm({ ...form, is_active: v })} />Active</label>
            </div>
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setOpen(false)}>Cancel</Button>
            <Button data-rbac="returns_management.manage_config" onClick={save} disabled={saveFormCheck.isPending}>
              {saveFormCheck.isPending && <Loader2 className="mr-1 h-4 w-4 animate-spin" />}Save
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
      <ReasonDialog request={reason} onClose={() => setReason(null)} />
    </div>
  );
}
