/**
 * Links a reported measure to the field of a published return form that collects it.
 * Reads and writes go through governed routines (`returns_metric_field_links`,
 * `returns_bind_form_field_metric`); the server decides scope and validity.
 */
import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { Button } from '@/components/ui/button';
import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Loader2, Trash2 } from 'lucide-react';
import { toast } from '@/hooks/use-toast';
import { useFormTemplateOptions } from '@/hooks/useWaveCConfig';

const db = () => supabase as unknown as { rpc: (fn: string, args?: Record<string, unknown>) => any };

interface FieldLink { form_template_id: string; form_name: string; field_name: string; label: string | null }
interface FieldOption { field_name: string; field_type: string; label: string | null }

export function MetricFieldLinks({ metricId }: { metricId: string }) {
  const qc = useQueryClient();
  const [formId, setFormId] = useState('');
  const [fieldName, setFieldName] = useState('');
  const { data: templates = [] } = useFormTemplateOptions();
  const published = templates.filter((t) => t.latest_published_version != null);

  const links = useQuery({
    queryKey: ['wave-c-config', 'metric-field-links', metricId],
    queryFn: async (): Promise<FieldLink[]> => {
      const { data, error } = await db().rpc('returns_metric_field_links', { _metric_id: metricId });
      if (error) throw new Error(error.message);
      return (data ?? []) as FieldLink[];
    },
  });

  const fields = useQuery({
    queryKey: ['wave-c-config', 'metric-field-options', formId],
    enabled: !!formId,
    queryFn: async (): Promise<FieldOption[]> => {
      const { data, error } = await db().rpc('returns_form_check_field_options', { _form_template_id: formId });
      if (error) throw new Error(error.message);
      return ((data as any)?.fields ?? []) as FieldOption[];
    },
  });

  const bind = useMutation({
    mutationFn: async (v: { formId: string; fieldName: string; metricId: string | null }) => {
      const { error } = await db().rpc('returns_bind_form_field_metric', {
        _form_template_id: v.formId, _field_name: v.fieldName, _metric_id: v.metricId,
      });
      if (error) throw new Error(error.message);
    },
    onSuccess: (_d, v) => {
      qc.invalidateQueries({ queryKey: ['wave-c-config', 'metric-field-links', metricId] });
      toast({ title: v.metricId ? 'Form field linked' : 'Form field link removed' });
      setFieldName('');
    },
    onError: (e: Error) => toast({ title: 'Link refused', description: e.message, variant: 'destructive' }),
  });

  return (
    <div className="space-y-3 rounded-lg border p-3">
      <div>
        <p className="text-sm font-medium">Collected from return form</p>
        <p className="text-xs text-muted-foreground">
          The value an institution enters in the linked field becomes this measure when the return is submitted.
        </p>
      </div>
      {links.isLoading ? (
        <Loader2 className="h-4 w-4 animate-spin text-muted-foreground" />
      ) : links.error ? (
        <p className="text-xs text-destructive">{(links.error as Error).message}</p>
      ) : (links.data ?? []).length === 0 ? (
        <p className="text-xs text-muted-foreground">No form field is linked yet.</p>
      ) : (
        <ul className="space-y-1" aria-label="Linked form fields">
          {(links.data ?? []).map((l) => (
            <li key={`${l.form_template_id}:${l.field_name}`} className="flex items-center justify-between gap-2 text-sm">
              <span>{l.form_name} — {l.label || l.field_name}</span>
              <Button
                type="button" variant="ghost" size="sm" aria-label={`Remove link to ${l.label || l.field_name}`}
                disabled={bind.isPending}
                onClick={() => bind.mutate({ formId: l.form_template_id, fieldName: l.field_name, metricId: null })}
              ><Trash2 className="h-4 w-4" /></Button>
            </li>
          ))}
        </ul>
      )}
      <div className="grid grid-cols-2 gap-3">
        <div className="space-y-1">
          <Label htmlFor="metric-link-form">Return form</Label>
          <Select value={formId} onValueChange={(v) => { setFormId(v); setFieldName(''); }}>
            <SelectTrigger id="metric-link-form"><SelectValue placeholder="Select a published form" /></SelectTrigger>
            <SelectContent>
              {published.map((t) => <SelectItem key={t.id} value={t.id}>{t.name}</SelectItem>)}
            </SelectContent>
          </Select>
        </div>
        <div className="space-y-1">
          <Label htmlFor="metric-link-field">Number field</Label>
          <Select value={fieldName} onValueChange={setFieldName} disabled={!formId || fields.isLoading}>
            <SelectTrigger id="metric-link-field"><SelectValue placeholder={formId ? 'Select a field' : 'Choose a form first'} /></SelectTrigger>
            <SelectContent>
              {(fields.data ?? []).map((f) => (
                <SelectItem key={f.field_name} value={f.field_name}>{f.label || f.field_name}</SelectItem>
              ))}
            </SelectContent>
          </Select>
          {fields.error && <p className="text-xs text-destructive">{(fields.error as Error).message}</p>}
        </div>
      </div>
      <div className="flex justify-end">
        <Button
          type="button" size="sm" data-rbac="returns_management.edit"
          disabled={!formId || !fieldName || bind.isPending}
          onClick={() => bind.mutate({ formId, fieldName, metricId })}
        >
          {bind.isPending && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}Link field
        </Button>
      </div>
    </div>
  );
}
