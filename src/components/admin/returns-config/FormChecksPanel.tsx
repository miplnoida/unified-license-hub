/**
 * RET-07 — Form checks: the financial checks enforced when a return is
 * submitted (`return_form_validation_rules`, read by `returns_validate_filing`).
 * Changes go only through `returns_save_form_check` and
 * `returns_set_form_check_active`; the server decides permission, regulator
 * scope and the field rules. The list follows the working regulator.
 */
import { useMemo, useState } from 'react';
import Swal from 'sweetalert2';
import { PermissionGate } from '@/components/auth/PermissionGate';
import { WorkingRegulatorBar } from '@/components/layout/WorkingRegulatorBar';
import { useRegulator } from '@/contexts/RegulatorContext';
import { Card, CardContent } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Checkbox } from '@/components/ui/checkbox';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import {
  Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle,
} from '@/components/ui/dialog';
import { Alert, AlertDescription } from '@/components/ui/alert';
import { AlertTriangle, Loader2, Pencil, Plus } from 'lucide-react';
import { toast } from '@/hooks/use-toast';
import {
  useReturnFormChecks, useReturnFormOptions, useFormCheckFieldOptions,
  useReturnFormCheckMutations, type ReturnFormCheck,
} from '@/hooks/useReturnFormChecks';
import {
  checksForRegulator, deactivateReasonProblem, formCheckProblems, formCheckRuleText,
  normaliseCode, type FormCheckInput, type FormCheckProblems,
} from '@/lib/returnFormCheck';

const NONE = 'none';
const emptyInput: FormCheckInput = {
  form_template_id: '', rule_code: '', label: '', message_template: '',
  lhs_field: '', rhs_fields: [], tolerance: '0.01', severity: 'ERROR',
};

function FieldError({ text }: { text?: string }) {
  return text ? <p className="text-xs text-destructive" role="alert">{text}</p> : null;
}

export function FormChecksPanel() {
  const { activeRegulatorId } = useRegulator();
  const { data: checks = [], isLoading, isError, error } = useReturnFormChecks();
  const { saveCheck, setActive } = useReturnFormCheckMutations();

  const [open, setOpen] = useState(false);
  const [editing, setEditing] = useState<ReturnFormCheck | null>(null);
  const [input, setInput] = useState<FormCheckInput>(emptyInput);
  const [problems, setProblems] = useState<FormCheckProblems>({});

  const { data: forms = [] } = useReturnFormOptions(open && !editing ? activeRegulatorId : null);
  const fieldOptions = useFormCheckFieldOptions(open && input.form_template_id ? input.form_template_id : null);
  const fields = fieldOptions.data?.fields ?? [];
  const hasPublished = fieldOptions.data?.has_published_version;

  const listed = useMemo(() => checksForRegulator(checks, activeRegulatorId), [checks, activeRegulatorId]);

  const openCreate = () => { setEditing(null); setInput(emptyInput); setProblems({}); setOpen(true); };
  const openEdit = (c: ReturnFormCheck) => {
    setEditing(c);
    setInput({
      form_template_id: c.form_template_id, rule_code: c.rule_code, label: c.label,
      message_template: c.message_template, lhs_field: c.lhs_field, rhs_fields: [...c.rhs_fields],
      tolerance: String(c.tolerance), severity: c.severity,
    });
    setProblems({});
    setOpen(true);
  };

  /** Change answers and clear the inline message of each answer that changed. */
  const update = (patch: Partial<FormCheckInput>) => {
    setInput((v) => ({ ...v, ...patch }));
    setProblems((p) => {
      const next = { ...p };
      for (const key of Object.keys(patch) as (keyof FormCheckInput)[]) delete next[key];
      return next;
    });
  };

  const toggleAdded = (name: string, on: boolean) =>
    update({ rhs_fields: on ? [...input.rhs_fields, name] : input.rhs_fields.filter((f) => f !== name) });

  const submit = async () => {
    const found = formCheckProblems(input, {
      isNew: !editing,
      fields: fieldOptions.data ? fields : null,
      hasPublishedVersion: hasPublished,
      numericOnly: true,
    });
    setProblems(found);
    if (Object.keys(found).length > 0) return;
    try {
      await saveCheck.mutateAsync({
        ...(editing ? { id: editing.id } : { form_template_id: input.form_template_id, rule_code: normaliseCode(input.rule_code) }),
        label: input.label.trim(),
        message_template: input.message_template.trim(),
        lhs_field: input.lhs_field,
        rhs_fields: input.rhs_fields,
        tolerance: input.tolerance.trim() === '' ? '0.01' : input.tolerance.trim(),
        severity: input.severity,
      });
      toast({ title: editing ? 'Form check updated' : 'Form check added' });
      setOpen(false);
    } catch (e: any) {
      toast({ title: 'Form check not saved', description: e.message, variant: 'destructive' });
    }
  };

  const changeState = async (c: ReturnFormCheck) => {
    let reason: string | null = null;
    if (c.is_active) {
      const res = await Swal.fire({
        title: 'Deactivate this form check?',
        text: `"${c.label}" will no longer be applied when returns using ${c.form_name} are checked. Returns already submitted keep their recorded results.`,
        input: 'textarea',
        inputLabel: 'Reason (required, at least 10 characters)',
        inputValidator: (value) => deactivateReasonProblem(value),
        icon: 'warning',
        showCancelButton: true,
        confirmButtonText: 'Deactivate',
      });
      if (!res.isConfirmed) return;
      reason = String(res.value ?? '').trim();
    } else {
      const res = await Swal.fire({
        title: 'Activate this form check?',
        text: `"${c.label}" will be applied the next time returns using ${c.form_name} are checked.`,
        icon: 'question',
        showCancelButton: true,
        confirmButtonText: 'Activate',
      });
      if (!res.isConfirmed) return;
    }
    try {
      await setActive.mutateAsync({ id: c.id, active: !c.is_active, reason });
      toast({ title: c.is_active ? 'Form check deactivated' : 'Form check activated' });
    } catch (e: any) {
      toast({ title: 'Form check not changed', description: e.message, variant: 'destructive' });
    }
  };

  return (
    <div className="space-y-3">
      <WorkingRegulatorBar module="returns_management" note="Form checks belong to the regulator that owns the form." />

      <div className="flex flex-wrap items-center justify-between gap-3">
        <p className="text-sm text-muted-foreground">
          Checks applied when a return is submitted: one number field must equal the sum of other number fields, within a tolerance.
        </p>
        <PermissionGate module="returns_management" action="manage_config">
          <Button data-rbac="returns_management.manage_config" onClick={openCreate} disabled={!activeRegulatorId}>
            <Plus className="mr-2 h-4 w-4" />Add form check
          </Button>
        </PermissionGate>
      </div>

      <Card><CardContent className="overflow-x-auto p-0">
        {isLoading ? (
          <div className="flex justify-center py-12"><Loader2 className="h-6 w-6 animate-spin text-muted-foreground" /></div>
        ) : isError ? (
          <Alert variant="destructive" className="m-4">
            <AlertTriangle className="h-4 w-4" />
            <AlertDescription>Form checks could not be loaded: {(error as Error)?.message}</AlertDescription>
          </Alert>
        ) : listed.length === 0 ? (
          <p className="p-6 text-center text-sm text-muted-foreground">
            {activeRegulatorId ? 'No form checks for this regulator yet.' : 'No working regulator is available for your account.'}
          </p>
        ) : (
          <Table>
            <TableHeader><TableRow>
              <TableHead>Code</TableHead><TableHead>Name</TableHead><TableHead>Form</TableHead>
              <TableHead>Rule</TableHead><TableHead>Tolerance</TableHead><TableHead>Severity</TableHead>
              <TableHead>Status</TableHead><TableHead className="w-48" />
            </TableRow></TableHeader>
            <TableBody>
              {listed.map((c) => (
                <TableRow key={c.id}>
                  <TableCell className="font-mono text-xs font-medium">{c.rule_code}</TableCell>
                  <TableCell>{c.label}</TableCell>
                  <TableCell>{c.form_name}</TableCell>
                  <TableCell className="font-mono text-xs text-muted-foreground">{formCheckRuleText(c.lhs_field, c.rhs_fields)}</TableCell>
                  <TableCell className="font-mono text-xs">{c.tolerance}</TableCell>
                  <TableCell><Badge variant="outline">{c.severity === 'ERROR' ? 'Blocks submission' : 'Warning'}</Badge></TableCell>
                  <TableCell><Badge variant={c.is_active ? 'default' : 'secondary'}>{c.is_active ? 'Active' : 'Inactive'}</Badge></TableCell>
                  <TableCell className="text-right">
                    <PermissionGate module="returns_management" action="manage_config">
                      <div className="flex justify-end gap-2">
                        <Button data-rbac="returns_management.manage_config" size="sm" variant="outline" onClick={() => openEdit(c)}>
                          <Pencil className="mr-1 h-3.5 w-3.5" />Edit
                        </Button>
                        <Button
                          data-rbac="returns_management.manage_config" size="sm" variant="outline"
                          disabled={setActive.isPending} onClick={() => changeState(c)}
                        >
                          {c.is_active ? 'Deactivate' : 'Activate'}
                        </Button>
                      </div>
                    </PermissionGate>
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        )}
      </CardContent></Card>

      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent className="max-h-[90vh] max-w-2xl overflow-y-auto">
          <DialogHeader>
            <DialogTitle>{editing ? 'Edit form check' : 'Add form check'}</DialogTitle>
            <DialogDescription>
              The total field must equal the sum of the fields added up. Only number fields on the form's published version can be used.
            </DialogDescription>
          </DialogHeader>
          <div className="space-y-4">
            <div className="grid gap-3 sm:grid-cols-2">
              <div className="space-y-1">
                <Label htmlFor="fc-form">Form <span className="text-destructive">*</span></Label>
                {editing ? (
                  <Input id="fc-form" value={editing.form_name} disabled />
                ) : (
                  <Select
                    value={input.form_template_id || NONE}
                    onValueChange={(v) => update({ form_template_id: v === NONE ? '' : v, lhs_field: '', rhs_fields: [] })}
                  >
                    <SelectTrigger id="fc-form"><SelectValue placeholder="Select a return form" /></SelectTrigger>
                    <SelectContent>
                      <SelectItem value={NONE}>Select a return form</SelectItem>
                      {forms.map((f) => <SelectItem key={f.id} value={f.id}>{f.name}</SelectItem>)}
                    </SelectContent>
                  </Select>
                )}
                <FieldError text={problems.form_template_id} />
              </div>
              <div className="space-y-1">
                <Label htmlFor="fc-code">Code <span className="text-destructive">*</span></Label>
                <Input
                  id="fc-code" className="font-mono" disabled={!!editing} placeholder="BALANCE_SHEET_EQUATION"
                  value={input.rule_code} onChange={(e) => update({ rule_code: e.target.value.toUpperCase() })}
                />
                <FieldError text={problems.rule_code} />
              </div>
            </div>

            <div className="space-y-1">
              <Label htmlFor="fc-label">Name <span className="text-destructive">*</span></Label>
              <Input id="fc-label" value={input.label} onChange={(e) => update({ label: e.target.value })} />
              <FieldError text={problems.label} />
            </div>

            {input.form_template_id && fieldOptions.isLoading && (
              <p className="flex items-center text-sm text-muted-foreground"><Loader2 className="mr-2 h-4 w-4 animate-spin" />Loading the form's number fields…</p>
            )}
            {fieldOptions.isError && (
              <Alert variant="destructive"><AlertDescription>{(fieldOptions.error as Error)?.message}</AlertDescription></Alert>
            )}
            {fieldOptions.data && hasPublished === false && (
              <Alert variant="destructive"><AlertDescription>This form has no published version</AlertDescription></Alert>
            )}
            {fieldOptions.data && hasPublished && fields.length === 0 && (
              <Alert><AlertDescription>The published version of this form has no number fields.</AlertDescription></Alert>
            )}

            <div className="space-y-1">
              <Label htmlFor="fc-lhs">Total field <span className="text-destructive">*</span></Label>
              <Select value={input.lhs_field || NONE} onValueChange={(v) => update({ lhs_field: v === NONE ? '' : v })}>
                <SelectTrigger id="fc-lhs"><SelectValue placeholder="Select the total field" /></SelectTrigger>
                <SelectContent>
                  <SelectItem value={NONE}>Select the total field</SelectItem>
                  {input.lhs_field && !fields.some((f) => f.field_name === input.lhs_field) && (
                    <SelectItem value={input.lhs_field}>{input.lhs_field} (not available)</SelectItem>
                  )}
                  {fields.map((f) => (
                    <SelectItem key={f.field_name} value={f.field_name}>{f.label ? `${f.label} (${f.field_name})` : f.field_name}</SelectItem>
                  ))}
                </SelectContent>
              </Select>
              <FieldError text={problems.lhs_field} />
            </div>

            <div className="space-y-1">
              <Label>Fields added up <span className="text-destructive">*</span></Label>
              <div className="max-h-48 space-y-1 overflow-y-auto rounded-md border p-2">
                {[...input.rhs_fields.filter((n) => !fields.some((f) => f.field_name === n)).map((n) => ({ field_name: n, label: `${n} (not available)`, field_type: null })),
                  ...fields.filter((f) => f.field_name !== input.lhs_field)].map((f) => (
                  <label key={f.field_name} className="flex items-center gap-2 text-sm">
                    <Checkbox
                      checked={input.rhs_fields.includes(f.field_name)}
                      onCheckedChange={(on) => toggleAdded(f.field_name, on === true)}
                    />
                    <span>{f.label || f.field_name}</span>
                    {f.label && f.field_type && <span className="font-mono text-xs text-muted-foreground">{f.field_name}</span>}
                  </label>
                ))}
                {fields.length === 0 && input.rhs_fields.length === 0 && (
                  <p className="text-sm text-muted-foreground">Select a form to see its number fields.</p>
                )}
              </div>
              <FieldError text={problems.rhs_fields} />
            </div>

            <div className="grid gap-3 sm:grid-cols-2">
              <div className="space-y-1">
                <Label htmlFor="fc-tolerance">Tolerance</Label>
                <Input id="fc-tolerance" inputMode="decimal" value={input.tolerance} onChange={(e) => update({ tolerance: e.target.value })} />
                <p className="text-xs text-muted-foreground">Largest difference still accepted. Default 0.01.</p>
                <FieldError text={problems.tolerance} />
              </div>
              <div className="space-y-1">
                <Label htmlFor="fc-severity">Severity <span className="text-destructive">*</span></Label>
                <Select value={input.severity} onValueChange={(v) => update({ severity: v })}>
                  <SelectTrigger id="fc-severity"><SelectValue /></SelectTrigger>
                  <SelectContent>
                    <SelectItem value="ERROR">Blocks submission</SelectItem>
                    <SelectItem value="WARNING">Warning only</SelectItem>
                  </SelectContent>
                </Select>
                <FieldError text={problems.severity} />
              </div>
            </div>

            <div className="space-y-1">
              <Label htmlFor="fc-message">Message shown to the institution <span className="text-destructive">*</span></Label>
              <Textarea id="fc-message" rows={3} value={input.message_template} onChange={(e) => update({ message_template: e.target.value })} />
              <p className="text-xs text-muted-foreground">
                Use {'{lhs}'} for the total, {'{rhs}'} for the sum and {'{diff}'} for the difference.
              </p>
              <FieldError text={problems.message_template} />
            </div>
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setOpen(false)}>Cancel</Button>
            <PermissionGate module="returns_management" action="manage_config">
              <Button data-rbac="returns_management.manage_config" onClick={submit} disabled={saveCheck.isPending}>
                {saveCheck.isPending && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}Save form check
              </Button>
            </PermissionGate>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </div>
  );
}
