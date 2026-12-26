/**
 * Propose a change to an institution's canonical record (registered address or
 * ownership) with a supporting document. The server command
 * `entity_change_propose` decides who may propose, validates every value and
 * submits the proposal for staff review; nothing is applied here.
 */
import { useMemo, useRef, useState } from 'react';
import { Loader2, Paperclip, X } from 'lucide-react';
import { toast } from 'sonner';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Checkbox } from '@/components/ui/checkbox';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Textarea } from '@/components/ui/textarea';
import { UploadRuleNote } from '@/components/shared/UploadRuleNote';
import { acceptUploadFiles, reportUploadError, uploadAccept } from '@/lib/uploadRules';
import {
  proposeChangeErrors, uploadChangeEvidence, type ProposeChangeKind, type ProposeChangeValues,
} from '@/lib/entityChangeProposal';
import { useProposeEntityChange } from '@/hooks/useWaveB';

const UPLOAD_FIELD = 'entity-change-evidence';
const SELF = 'self';

const Req = () => <span className="text-destructive" aria-hidden="true"> *</span>;

export interface OwnedOption { partyId: string; name: string }

export function ProposeChangeCard({ entityId, entityName, currentAddress, ownedOptions, openRequests }: {
  entityId: string;
  entityName: string;
  currentAddress: string | null;
  /** Recorded organisation owners an interest may be held in, besides the institution itself. */
  ownedOptions: OwnedOption[];
  openRequests: Array<{ id: string; label: string }>;
}) {
  const propose = useProposeEntityChange();
  const fileInput = useRef<HTMLInputElement>(null);
  const [kind, setKind] = useState<ProposeChangeKind>('REGISTERED_ADDRESS');
  const [address, setAddress] = useState('');
  const [ownerName, setOwnerName] = useState('');
  const [ownerKind, setOwnerKind] = useState<'PERSON' | 'ORGANIZATION'>('PERSON');
  const [owned, setOwned] = useState<string>(SELF);
  const [economic, setEconomic] = useState('');
  const [voting, setVoting] = useState('');
  const [controller, setController] = useState(false);
  const [ubo, setUbo] = useState(false);
  const [effective, setEffective] = useState('');
  const [summary, setSummary] = useState('');
  const [requestId, setRequestId] = useState<string>('none');
  const [files, setFiles] = useState<File[]>([]);
  const [showErrors, setShowErrors] = useState(false);
  const [busy, setBusy] = useState(false);

  const values: ProposeChangeValues = useMemo(() => ({
    kind, address, ownerName, ownerKind, economic, voting, summary, fileCount: files.length,
  }), [kind, address, ownerName, ownerKind, economic, voting, summary, files.length]);
  const errors = proposeChangeErrors(values, currentAddress);
  const err = (key: keyof typeof errors) => (showErrors ? errors[key] : undefined);

  const reset = () => {
    setAddress(''); setOwnerName(''); setOwnerKind('PERSON'); setOwned(SELF); setEconomic(''); setVoting('');
    setController(false); setUbo(false); setEffective(''); setSummary(''); setRequestId('none'); setFiles([]);
    setShowErrors(false); reportUploadError(UPLOAD_FIELD, null);
  };

  const addFiles = async (list: FileList | null) => {
    const accepted = await acceptUploadFiles(list, 'any', UPLOAD_FIELD);
    if (fileInput.current) fileInput.current.value = '';
    const tooLarge = accepted.find((f) => f.size > 20 * 1024 * 1024);
    if (tooLarge) { reportUploadError(UPLOAD_FIELD, 'File must be 20 MB or smaller.'); return; }
    setFiles((prev) => [...prev, ...accepted].slice(0, 5));
  };

  const submit = async () => {
    setShowErrors(true);
    if (Object.keys(errors).length > 0) {
      const first = document.querySelector<HTMLElement>('[data-propose-change] [aria-invalid="true"]');
      first?.focus();
      return;
    }
    setBusy(true);
    try {
      const evidence = [];
      for (const file of files) evidence.push({ path: await uploadChangeEvidence(entityId, file), name: file.name });
      const result = await propose.mutateAsync({
        entityId, kind, summary: summary.trim(), evidence,
        effectiveDate: effective || null,
        requestId: requestId === 'none' ? null : requestId,
        details: kind === 'REGISTERED_ADDRESS'
          ? { address: address.trim() }
          : {
            owner_name: ownerName.trim(), owner_kind: ownerKind,
            owned_party_id: owned === SELF ? null : owned,
            economic_interest_percentage: economic.trim(), voting_rights_percentage: voting.trim(),
            is_controller: controller, is_ubo: ownerKind === 'PERSON' && ubo,
          },
      });
      toast.success(`Change ${result.change_set_number} submitted for review`);
      reset();
    } catch (e: any) {
      toast.error(e?.message || 'The change could not be submitted.');
    } finally {
      setBusy(false);
    }
  };

  const fieldError = (key: keyof typeof errors, id: string) => err(key)
    ? <p id={id} role="alert" className="mt-1 text-xs font-medium text-destructive">{err(key)}</p> : null;

  return (
    <Card data-propose-change>
      <CardHeader className="pb-3">
        <CardTitle className="text-base">Propose a change</CardTitle>
        <CardDescription>
          The change is sent for review with your supporting document. The record changes only after it is approved.
        </CardDescription>
      </CardHeader>
      <CardContent className="space-y-4 text-sm">
        <div className="grid gap-3 sm:grid-cols-2">
          <div>
            <Label htmlFor="pc-kind" className="text-xs">Change type<Req /></Label>
            <Select value={kind} onValueChange={(v) => { setKind(v as ProposeChangeKind); setShowErrors(false); }}>
              <SelectTrigger id="pc-kind"><SelectValue /></SelectTrigger>
              <SelectContent>
                <SelectItem value="REGISTERED_ADDRESS">Registered address</SelectItem>
                <SelectItem value="OWNERSHIP">Ownership</SelectItem>
              </SelectContent>
            </Select>
          </div>
          <div>
            <Label htmlFor="pc-effective" className="text-xs">Effective date</Label>
            <Input id="pc-effective" type="date" value={effective} onChange={(e) => setEffective(e.target.value)} />
          </div>
        </div>

        {kind === 'REGISTERED_ADDRESS' ? (
          <div className="grid gap-3 sm:grid-cols-2">
            <div>
              <p className="text-xs text-muted-foreground">Current registered address</p>
              <p className="font-medium">{currentAddress || 'Not recorded'}</p>
            </div>
            <div>
              <Label htmlFor="pc-address" className="text-xs">New registered address<Req /></Label>
              <Textarea id="pc-address" rows={3} maxLength={500} value={address}
                aria-invalid={!!err('address')} aria-describedby="pc-address-error"
                onChange={(e) => setAddress(e.target.value)} />
              {fieldError('address', 'pc-address-error')}
            </div>
          </div>
        ) : (
          <div className="grid gap-3 sm:grid-cols-2">
            <div>
              <Label htmlFor="pc-owner-name" className="text-xs">Owner name<Req /></Label>
              <Input id="pc-owner-name" maxLength={200} value={ownerName}
                aria-invalid={!!err('ownerName')} aria-describedby="pc-owner-name-error"
                onChange={(e) => setOwnerName(e.target.value)} />
              {fieldError('ownerName', 'pc-owner-name-error')}
            </div>
            <div>
              <Label htmlFor="pc-owner-kind" className="text-xs">Owner type<Req /></Label>
              <Select value={ownerKind} onValueChange={(v) => setOwnerKind(v as 'PERSON' | 'ORGANIZATION')}>
                <SelectTrigger id="pc-owner-kind"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="PERSON">Person</SelectItem>
                  <SelectItem value="ORGANIZATION">Organisation</SelectItem>
                </SelectContent>
              </Select>
            </div>
            <div className="sm:col-span-2">
              <Label htmlFor="pc-owned" className="text-xs">Holds the interest in<Req /></Label>
              <Select value={owned} onValueChange={setOwned}>
                <SelectTrigger id="pc-owned"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value={SELF}>{entityName} (this institution)</SelectItem>
                  {ownedOptions.map((o) => <SelectItem key={o.partyId} value={o.partyId}>{o.name} (recorded owner)</SelectItem>)}
                </SelectContent>
              </Select>
              <p className="mt-1 text-xs text-muted-foreground">Choose a recorded owner to record who stands behind that company.</p>
            </div>
            <div>
              <Label htmlFor="pc-economic" className="text-xs">Economic interest (%)<Req /></Label>
              <Input id="pc-economic" inputMode="decimal" value={economic}
                aria-invalid={!!err('economic')} aria-describedby="pc-economic-error"
                onChange={(e) => setEconomic(e.target.value)} />
              {fieldError('economic', 'pc-economic-error')}
            </div>
            <div>
              <Label htmlFor="pc-voting" className="text-xs">Voting rights (%)<Req /></Label>
              <Input id="pc-voting" inputMode="decimal" value={voting}
                aria-invalid={!!err('voting')} aria-describedby="pc-voting-error"
                onChange={(e) => setVoting(e.target.value)} />
              {fieldError('voting', 'pc-voting-error')}
            </div>
            <label className="flex items-center gap-2 text-sm">
              <Checkbox checked={controller} onCheckedChange={(v) => setController(v === true)} /> Controls the company
            </label>
            {ownerKind === 'PERSON' && (
              <label className="flex items-center gap-2 text-sm">
                <Checkbox checked={ubo} onCheckedChange={(v) => setUbo(v === true)} /> Ultimate beneficial owner
              </label>
            )}
          </div>
        )}

        <div className="grid gap-3 sm:grid-cols-2">
          <div>
            <Label htmlFor="pc-summary" className="text-xs">Reason for the change<Req /></Label>
            <Textarea id="pc-summary" rows={3} maxLength={1000} value={summary}
              aria-invalid={!!err('summary')} aria-describedby="pc-summary-error"
              onChange={(e) => setSummary(e.target.value)} />
            {fieldError('summary', 'pc-summary-error')}
          </div>
          <div>
            <Label htmlFor="pc-evidence" className="text-xs">Supporting document<Req /></Label>
            <Input id="pc-evidence" ref={fileInput} type="file" multiple accept={uploadAccept('any')}
              aria-invalid={!!err('evidence')} aria-describedby="pc-evidence-error"
              onChange={(e) => void addFiles(e.target.files)} />
            <UploadRuleNote field={UPLOAD_FIELD} rule="any" maxSizeMB={20} />
            {fieldError('evidence', 'pc-evidence-error')}
            {files.length > 0 && (
              <ul className="mt-2 space-y-1">
                {files.map((f, i) => (
                  <li key={`${f.name}-${i}`} className="flex items-center justify-between rounded border px-2 py-1 text-xs">
                    <span className="flex items-center gap-1.5 truncate"><Paperclip className="h-3.5 w-3.5 shrink-0" />{f.name}</span>
                    <Button type="button" variant="ghost" size="sm" className="h-6 px-1" aria-label={`Remove ${f.name}`}
                      onClick={() => setFiles((prev) => prev.filter((_, n) => n !== i))}><X className="h-3.5 w-3.5" /></Button>
                  </li>
                ))}
              </ul>
            )}
          </div>
        </div>

        {openRequests.length > 0 && (
          <div className="sm:max-w-md">
            <Label htmlFor="pc-request" className="text-xs">Related regulatory request</Label>
            <Select value={requestId} onValueChange={setRequestId}>
              <SelectTrigger id="pc-request"><SelectValue /></SelectTrigger>
              <SelectContent>
                <SelectItem value="none">None</SelectItem>
                {openRequests.map((r) => <SelectItem key={r.id} value={r.id}>{r.label}</SelectItem>)}
              </SelectContent>
            </Select>
          </div>
        )}

        <div className="flex gap-2">
          <Button data-rbac="entity_structure.propose" size="sm" onClick={() => void submit()} disabled={busy}>
            {busy && <Loader2 className="mr-1.5 h-3.5 w-3.5 animate-spin" />} Submit for review
          </Button>
          <Button size="sm" variant="outline" onClick={reset} disabled={busy}>Clear</Button>
        </div>
      </CardContent>
    </Card>
  );
}

export default ProposeChangeCard;
