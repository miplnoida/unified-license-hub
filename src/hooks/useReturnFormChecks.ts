/**
 * Returns form checks (RET-07). The list is read through the existing staff
 * read rule; every change goes through `returns_save_form_check` /
 * `returns_set_form_check_active`, which enforce permission, regulator scope
 * and the field rules. Nothing here writes the table directly.
 */
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import type { FormCheckField } from '@/lib/returnFormCheck';

const db = () => supabase as unknown as {
  from: (table: string) => any;
  rpc: (fn: string, args?: Record<string, unknown>) => any;
};

export interface ReturnFormCheck {
  id: string;
  form_template_id: string;
  form_name: string;
  regulator_id: string | null;
  rule_code: string;
  label: string;
  message_template: string;
  lhs_field: string;
  rhs_fields: string[];
  tolerance: number;
  severity: 'ERROR' | 'WARNING';
  is_active: boolean;
  updated_at: string;
}

export interface ReturnFormOption { id: string; name: string; regulator_id: string | null }

export interface FormCheckFieldOptions { has_published_version: boolean; fields: FormCheckField[] }

const KEY = ['returns-config', 'form-checks'] as const;

export function useReturnFormChecks() {
  return useQuery({
    queryKey: KEY,
    queryFn: async (): Promise<ReturnFormCheck[]> => {
      const { data, error } = await db()
        .from('return_form_validation_rules')
        .select('id, form_template_id, rule_code, label, message_template, lhs_field, rhs_fields, tolerance, severity, is_active, updated_at, form_templates(name, regulator_id)')
        .order('rule_code');
      if (error) throw new Error(error.message);
      // Configuration staff cannot read the form tables directly, so the form's
      // name and regulator come from the server lookup; the joined row is only a fallback.
      const owners = new Map<string, { name: string; regulator_id: string | null }>();
      const lookup = await db().rpc('returns_form_template_options', {});
      if (!lookup.error) for (const o of (lookup.data ?? []) as any[]) owners.set(o.id, o);
      return ((data ?? []) as any[]).map((r) => ({
        id: r.id,
        form_template_id: r.form_template_id,
        form_name: owners.get(r.form_template_id)?.name ?? r.form_templates?.name ?? 'Form',
        regulator_id: owners.get(r.form_template_id)?.regulator_id ?? r.form_templates?.regulator_id ?? null,
        rule_code: r.rule_code,
        label: r.label,
        message_template: r.message_template,
        lhs_field: r.lhs_field,
        rhs_fields: r.rhs_fields ?? [],
        tolerance: Number(r.tolerance),
        severity: r.severity,
        is_active: r.is_active,
        updated_at: r.updated_at,
      }));
    },
  });
}

/** Return forms of one regulator, for the "Add form check" form picker. */
export function useReturnFormOptions(regulatorId: string | null) {
  return useQuery({
    queryKey: [...KEY, 'forms', regulatorId],
    enabled: !!regulatorId,
    queryFn: async (): Promise<ReturnFormOption[]> => {
      const { data, error } = await db().rpc('returns_form_template_options', { _regulator_id: regulatorId });
      if (error) throw new Error(error.message);
      return (data ?? []) as ReturnFormOption[];
    },
  });
}

/** Number fields on the form's currently published version (server answer). */
export function useFormCheckFieldOptions(formTemplateId: string | null) {
  return useQuery({
    queryKey: [...KEY, 'fields', formTemplateId],
    enabled: !!formTemplateId,
    queryFn: async (): Promise<FormCheckFieldOptions> => {
      const { data, error } = await db().rpc('returns_form_check_field_options', { _form_template_id: formTemplateId });
      if (error) throw new Error(error.message);
      return { has_published_version: !!data?.has_published_version, fields: (data?.fields ?? []) as FormCheckField[] };
    },
  });
}

export function useReturnFormCheckMutations() {
  const qc = useQueryClient();
  const done = () => qc.invalidateQueries({ queryKey: KEY });

  const saveCheck = useMutation({
    mutationFn: async (payload: Record<string, unknown>) => {
      const { data, error } = await db().rpc('returns_save_form_check', { _payload: payload });
      if (error) throw new Error(error.message);
      return data as string;
    },
    onSuccess: done,
  });

  const setActive = useMutation({
    mutationFn: async (v: { id: string; active: boolean; reason?: string | null }) => {
      const { error } = await db().rpc('returns_set_form_check_active', {
        _check_id: v.id, _active: v.active, _reason: v.reason ?? null,
      });
      if (error) throw new Error(error.message);
    },
    onSuccess: done,
  });

  return { saveCheck, setActive };
}
