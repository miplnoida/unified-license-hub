import { useEffect, useMemo, useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { Label } from '@/components/ui/label';
import { Input } from '@/components/ui/input';
import { Checkbox } from '@/components/ui/checkbox';
import { RadioGroup, RadioGroupItem } from '@/components/ui/radio-group';
import {
  collectProposals,
  resolveProposals,
  EMPTY_CHOICE,
  type ProposalChoice,
  type ProposalResolution,
} from '@/lib/fp/proposedConditions';

interface Props {
  assessmentId: string | null | undefined;
  /** Reports the adopted conditions, declined proposals and any outstanding problem. */
  onChange: (resolution: ProposalResolution) => void;
}

/**
 * Lists the conditions committee members proposed for a case and lets the
 * decision-maker adopt or decline each one before the determination is recorded.
 */
export function FpProposedConditionsResolver({ assessmentId, onChange }: Props) {
  const [choices, setChoices] = useState<Record<string, ProposalChoice>>({});

  const { data: proposals = [], isError } = useQuery({
    queryKey: ['fp_proposed_conditions', assessmentId],
    enabled: !!assessmentId,
    queryFn: async () => {
      const { data, error } = await (supabase as any)
        .from('fp_committee_votes')
        .select('member_id, vote, proposed_conditions')
        .eq('assessment_id', assessmentId)
        .eq('vote', 'conditional');
      if (error) throw error;
      return collectProposals(data ?? []);
    },
  });

  useEffect(() => { setChoices({}); }, [assessmentId]);

  const resolution = useMemo(() => resolveProposals(proposals, choices), [proposals, choices]);
  useEffect(() => { onChange(resolution); }, [resolution]); // eslint-disable-line react-hooks/exhaustive-deps

  const set = (id: string, patch: Partial<ProposalChoice>) =>
    setChoices((prev) => ({ ...prev, [id]: { ...(prev[id] ?? EMPTY_CHOICE), ...patch } }));

  if (isError) {
    return <p className="text-xs text-destructive">The committee's proposed conditions could not be loaded.</p>;
  }
  if (proposals.length === 0) return null;

  return (
    <div className="rounded-md border p-3 space-y-3" data-testid="fp-proposed-conditions">
      <div>
        <p className="text-sm font-medium">Conditions proposed by the committee</p>
        <p className="text-xs text-muted-foreground">
          Adopt each one as a condition of this determination, or decline it with a reason.
        </p>
      </div>
      {proposals.map((p, idx) => {
        const c = choices[p.id] ?? EMPTY_CHOICE;
        return (
          <div key={p.id} className="space-y-2 border-t pt-2 first:border-t-0 first:pt-0">
            <p className="text-sm">{idx + 1}. {p.text}</p>
            <RadioGroup
              className="flex gap-4"
              value={c.action}
              onValueChange={(v) => set(p.id, { action: v as ProposalChoice['action'] })}
            >
              <div className="flex items-center gap-1.5">
                <RadioGroupItem value="adopt" id={`adopt-${p.id}`} />
                <Label htmlFor={`adopt-${p.id}`} className="text-sm font-normal">Adopt</Label>
              </div>
              <div className="flex items-center gap-1.5">
                <RadioGroupItem value="decline" id={`decline-${p.id}`} />
                <Label htmlFor={`decline-${p.id}`} className="text-sm font-normal">Decline</Label>
              </div>
            </RadioGroup>
            {c.action === 'adopt' && (
              <div className="flex items-center gap-2">
                <Checkbox
                  id={`pre-${p.id}`}
                  checked={c.preLicensing}
                  onCheckedChange={(v) => set(p.id, { preLicensing: v === true })}
                />
                <Label htmlFor={`pre-${p.id}`} className="text-sm font-normal">
                  Must be met before licensing
                </Label>
              </div>
            )}
            {c.action === 'decline' && (
              <Input
                aria-label={`Reason for declining condition ${idx + 1}`}
                placeholder="Reason for declining (min 10 characters)"
                value={c.reason}
                onChange={(e) => set(p.id, { reason: e.target.value })}
              />
            )}
          </div>
        );
      })}
      {resolution.problem && <p className="text-xs text-destructive">{resolution.problem}</p>}
    </div>
  );
}
