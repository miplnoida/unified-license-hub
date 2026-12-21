import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import type { CommitteeRegulatorOption } from '@/lib/fp/committeeRegulator';

interface Props {
  options: CommitteeRegulatorOption[];
  value: string;
  onChange: (id: string) => void;
  problem: string | null;
}

/** Regulator a new committee belongs to: fixed when the creator has one, a choice when several. */
export function FpCommitteeRegulatorField({ options, value, onChange, problem }: Props) {
  return (
    <div data-testid="fp-committee-regulator">
      <Label>
        Regulator <span className="text-red-500">*</span>
      </Label>
      {options.length === 1 ? (
        <p className="text-sm font-medium py-2">{options[0].name}</p>
      ) : options.length > 1 ? (
        <Select value={value || undefined} onValueChange={onChange}>
          <SelectTrigger aria-label="Regulator">
            <SelectValue placeholder="Select regulator…" />
          </SelectTrigger>
          <SelectContent>
            {options.map((o) => (
              <SelectItem key={o.id} value={o.id}>{o.name}</SelectItem>
            ))}
          </SelectContent>
        </Select>
      ) : null}
      {problem && <p className="text-xs text-destructive mt-1">{problem}</p>}
    </div>
  );
}
