/**
 * The institution's own formally issued enforcement notices and decisions.
 * Read only from the membership-gated `enforcement_institution_cases` routine, which never
 * returns internal assessment, evidence notes, internal rationale or officer names.
 */
import { useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { toast } from 'sonner';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { formatDateOnly, formatDateTime } from '@/lib/datetime';

const sb = supabase as any;
const words = (v?: string | null) => (v ?? '').replace(/_/g, ' ') || '—';

interface InstitutionCase {
  id: string; case_number: string | null; institution: string; enforcement_type: string | null;
  notice_reference: string | null; notice_issued_at: string | null; legal_basis: string | null;
  representation_deadline: string | null; can_submit_representation: boolean; can_lodge_appeal: boolean;
  closed_at: string | null;
  decision: null | { decision_at: string; outcome: string | null; sanction_type: string | null; sanction_detail: string | null;
    directive_detail: string | null; effective_date: string | null; appeal_deadline: string | null; rationale?: string | null };
  representations: Array<{ received_at: string; summary: string; channel: string | null }>;
  obligations: Array<{ obligation: string; deadline: string | null; status: string }>;
  appeals: Array<{ lodged_at: string; grounds: string; status: string; decision: string | null; decision_at: string | null; effect_on_action: string | null }>;
}

function Field({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div>
      <div className="text-xs text-muted-foreground">{label}</div>
      <div className="text-sm font-semibold">{children}</div>
    </div>
  );
}

function SubmitBox({ caseId, kind, label, button }: { caseId: string; kind: 'REPRESENTATION' | 'APPEAL'; label: string; button: string }) {
  const qc = useQueryClient();
  const [text, setText] = useState('');
  const submit = useMutation({
    mutationFn: async () => {
      const { error } = await sb.rpc('enforcement_institution_submit', { _case_id: caseId, _kind: kind, _payload: { text: text.trim() } });
      if (error) throw new Error(error.message);
    },
    onSuccess: () => {
      toast.success(kind === 'APPEAL' ? 'Appeal lodged' : 'Representation submitted');
      setText('');
      qc.invalidateQueries({ queryKey: ['institution-enforcement'] });
    },
    onError: (e: Error) => toast.error(e.message),
  });
  const id = `${kind.toLowerCase()}-${caseId}`;
  return (
    <div className="space-y-2 rounded-md border p-3">
      <Label htmlFor={id}>{label} <span className="text-destructive">*</span></Label>
      <Textarea id={id} rows={3} value={text} onChange={(e) => setText(e.target.value)} />
      {text.trim().length > 0 && text.trim().length < 20 && (
        <p className="text-xs text-destructive">Please enter at least 20 characters.</p>
      )}
      <Button size="sm" disabled={text.trim().length < 20 || submit.isPending} onClick={() => submit.mutate()}>{button}</Button>
    </div>
  );
}

export function InstitutionEnforcementPanel() {
  const { user } = useAuth();
  const { data = [], isLoading, error } = useQuery({
    queryKey: ['institution-enforcement', user?.id],
    enabled: !!user?.id,
    refetchOnMount: 'always',
    queryFn: async (): Promise<InstitutionCase[]> => {
      const { data, error } = await sb.rpc('enforcement_institution_cases');
      if (error) throw error;
      return (data ?? []) as InstitutionCase[];
    },
  });

  return (
    <Card data-testid="institution-enforcement">
      <CardHeader>
        <CardTitle className="text-base">Enforcement notices and decisions</CardTitle>
        <p className="text-sm text-muted-foreground">Notices and decisions formally issued to your institution, with your representations and appeals.</p>
      </CardHeader>
      <CardContent className="space-y-4">
        {isLoading && <p className="text-sm text-muted-foreground">Loading…</p>}
        {error && <p className="text-sm text-destructive">Enforcement notices could not be loaded. Please try again.</p>}
        {!isLoading && !error && data.length === 0 && (
          <p className="text-sm text-muted-foreground">No enforcement notice has been issued to your institution.</p>
        )}
        {data.map((c) => (
          <div key={c.id} className="space-y-3 rounded-md border p-4" data-testid={`institution-enforcement-${c.case_number}`}>
            <div className="flex flex-wrap items-center gap-2">
              <span className="font-mono text-sm font-semibold">{c.case_number ?? 'Enforcement case'}</span>
              <Badge variant="outline" className="capitalize">{words(c.enforcement_type)}</Badge>
              {c.closed_at && <Badge variant="outline">Closed</Badge>}
              <span className="text-sm text-muted-foreground">{c.institution}</span>
            </div>
            <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
              <Field label="Notice reference">{c.notice_reference ?? '—'}</Field>
              <Field label="Notice issued">{c.notice_issued_at ? formatDateTime(c.notice_issued_at) : '—'}</Field>
              <Field label="Representations due">{c.representation_deadline ? formatDateOnly(c.representation_deadline) : '—'}</Field>
              <Field label="Legal basis">{c.legal_basis ?? '—'}</Field>
            </div>

            {c.decision ? (
              <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                <Field label="Decision date">{formatDateTime(c.decision.decision_at)}</Field>
                <Field label="Outcome"><span className="capitalize">{words(c.decision.outcome)}</span></Field>
                <Field label="Sanction"><span className="capitalize">{words(c.decision.sanction_type)}</span></Field>
                <Field label="Appeal by">{c.decision.appeal_deadline ? formatDateOnly(c.decision.appeal_deadline) : '—'}</Field>
                {c.decision.rationale && (
                  <div className="sm:col-span-2 lg:col-span-4" data-testid="institution-decision-rationale">
                    <Field label="Reasons for the decision">{c.decision.rationale}</Field>
                  </div>
                )}
                {(c.decision.directive_detail || c.decision.sanction_detail) && (
                  <div className="sm:col-span-2 lg:col-span-4">
                    <Field label="Directive or sanction">{c.decision.directive_detail ?? c.decision.sanction_detail}</Field>
                  </div>
                )}
              </div>
            ) : (
              <p className="text-sm text-muted-foreground">No decision has been issued yet.</p>
            )}

            {c.obligations.length > 0 && (
              <div>
                <div className="text-xs text-muted-foreground">Obligations</div>
                <ul className="mt-1 space-y-1 text-sm">
                  {c.obligations.map((o, i) => (
                    <li key={i}><span className="font-semibold">{o.obligation}</span> — due {o.deadline ? formatDateOnly(o.deadline) : '—'} · <span className="capitalize">{words(o.status)}</span></li>
                  ))}
                </ul>
              </div>
            )}

            {c.representations.length > 0 && (
              <div>
                <div className="text-xs text-muted-foreground">Representations on record</div>
                <ul className="mt-1 space-y-1 text-sm">
                  {c.representations.map((r, i) => (
                    <li key={i}><span className="text-muted-foreground">{formatDateTime(r.received_at)}:</span> {r.summary}</li>
                  ))}
                </ul>
              </div>
            )}

            {c.appeals.length > 0 && (
              <div>
                <div className="text-xs text-muted-foreground">Appeals</div>
                <ul className="mt-1 space-y-1 text-sm">
                  {c.appeals.map((a, i) => (
                    <li key={i}>
                      <span className="text-muted-foreground">{formatDateTime(a.lodged_at)}:</span> {a.grounds}{' '}
                      <Badge variant="outline" className="ml-1 capitalize">{a.status === 'decided' ? `Determined: ${words(a.decision)}` : 'Awaiting determination'}</Badge>
                    </li>
                  ))}
                </ul>
              </div>
            )}

            {c.can_submit_representation && (
              <SubmitBox caseId={c.id} kind="REPRESENTATION" label="Your representation" button="Submit representation" />
            )}
            {c.can_lodge_appeal && (
              <SubmitBox caseId={c.id} kind="APPEAL" label="Grounds of appeal" button="Lodge appeal" />
            )}
          </div>
        ))}
      </CardContent>
    </Card>
  );
}
