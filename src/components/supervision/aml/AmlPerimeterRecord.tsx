/**
 * Records whether AML/CFT supervision applies to an institution, with the basis.
 * The governed command `supervisory_domain_perimeter_set` decides who may record
 * it and keeps the history; this form only collects the two values.
 */
import { useState } from 'react';
import { useMutation, useQueryClient } from '@tanstack/react-query';
import { toast } from 'sonner';
import { supabase } from '@/integrations/supabase/client';
import { Button } from '@/components/ui/button';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';

const plain = (e: any) => {
  const m = String(e?.message ?? '');
  if (/perimeter_basis_required/i.test(m)) return 'State why AML/CFT supervision does or does not apply (at least 10 characters).';
  if (/not_authori[sz]ed|permission|42501/i.test(m)) return 'You do not have permission to record AML/CFT applicability.';
  if (/scope/i.test(m)) return 'This institution is outside your supervisory responsibilities.';
  return m || 'The applicability record could not be saved.';
};

export function AmlPerimeterRecord({ entityId }: { entityId: string }) {
  const qc = useQueryClient();
  const [basis, setBasis] = useState('');
  const save = useMutation({
    mutationFn: async (applies: boolean) => {
      const { error } = await (supabase.rpc as any)('supervisory_domain_perimeter_set', {
        _entity_id: entityId, _domain_code: 'AML_CFT', _is_applicable: applies, _basis: basis,
      });
      if (error) throw error;
      return applies;
    },
    onSuccess: (applies) => {
      toast.success(applies ? 'AML/CFT supervision recorded as applicable' : 'AML/CFT supervision recorded as not applicable');
      setBasis('');
      qc.invalidateQueries({ queryKey: ['assessment-creation-eligibility'] });
      qc.invalidateQueries({ queryKey: ['aml'] });
      qc.invalidateQueries({ queryKey: ['aml-portfolio'] });
    },
    onError: (e) => toast.error(plain(e)),
  });
  const short = basis.trim().length < 10;
  return (
    <div className="space-y-2 rounded-md border p-3" data-testid="aml-perimeter-record">
      <Label htmlFor="aml-perimeter-basis">Basis for AML/CFT applicability <span className="text-destructive">*</span></Label>
      <Textarea id="aml-perimeter-basis" rows={3} value={basis} onChange={(e) => setBasis(e.target.value)}
        placeholder="Why AML/CFT supervision does or does not apply to this institution" />
      <div className="flex flex-wrap gap-2">
        <Button data-rbac="aml_supervision.approve" size="sm" disabled={short || save.isPending} onClick={() => save.mutate(true)}>Record as applicable</Button>
        <Button data-rbac="aml_supervision.approve" size="sm" variant="outline" disabled={short || save.isPending} onClick={() => save.mutate(false)}>Record as not applicable</Button>
      </div>
    </div>
  );
}
