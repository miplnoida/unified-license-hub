import { useMemo, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Label } from '@/components/ui/label';
import { Textarea } from '@/components/ui/textarea';
import { Progress } from '@/components/ui/progress';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { AlertTriangle, ArrowLeft, ArrowRight, CheckCircle2, Clock, Loader2, RotateCcw, Save } from 'lucide-react';
import { GuardedButton } from '@/components/auth/GuardedButton';
import { PermissionGate } from '@/components/auth/PermissionGate';
import { useQuery } from '@tanstack/react-query';
import { fetchProfileNames } from '@/lib/profileNames';
import { formatDateTime } from '@/lib/datetime';
import {
  OBSERVANCE_LEVELS,
  labelOf,
  observanceTone,
  usePaymentOperator,
  usePfmiApplicability,
  usePfmiAssessment,
  usePfmiAssessmentPrinciples,
  usePfmiPrinciples,
  useCompletePfmiAssessment,
  useApprovePfmiAssessment,
  useReturnPfmiAssessment,
  useSavePfmiPrinciple,
} from '@/hooks/usePaymentSystems';
import {
  PFMI_NO_INSTITUTION_WARNING,
  countPfmiRated,
  isPfmiEditable,
  pfmiNeedsFollowUp,
  pfmiProposedOverall,
  pfmiRegulatorScore,
  pfmiStatusLabel,
} from '@/lib/prudentialAssessmentRules';

export default function PfmiAssessmentWizard() {
  const { assessmentId } = useParams<{ assessmentId: string }>();
  const navigate = useNavigate();
  const { data: assessment, isLoading } = usePfmiAssessment(assessmentId);
  const { data: operator } = usePaymentOperator(assessment?.operator_id);
  const { data: catalogue = [] } = usePfmiPrinciples();
  const { data: applicability = [] } = usePfmiApplicability(operator?.operator_type);
  const { data: rows = [] } = usePfmiAssessmentPrinciples(assessmentId);
  const savePrinciple = useSavePfmiPrinciple(assessmentId);
  const complete = useCompletePfmiAssessment(assessmentId);
  const approve = useApprovePfmiAssessment(assessmentId);
  const sendBack = useReturnPfmiAssessment(assessmentId);
  // Officer names come from the one name lookup (`profile_names`); a failed lookup is said, not guessed.
  const actorIds = [assessment?.submitted_by, assessment?.approved_by, assessment?.returned_by]
    .filter((v): v is string => !!v).sort();
  const names = useQuery({
    queryKey: ['pfmi-assessment-actor-names', actorIds],
    enabled: actorIds.length > 0,
    staleTime: 5 * 60 * 1000,
    queryFn: async () => {
      const { data, error } = await fetchProfileNames(actorIds);
      if (error) throw new Error(error.message);
      return new Map(data.map(r => [r.id, r.full_name || r.email || '']));
    },
  });
  const who = (id?: string | null) => {
    if (!id) return 'an officer not recorded';
    if (names.isLoading) return '…';
    if (names.isError) return 'name unavailable';
    return names.data?.get(id) || 'name unavailable';
  };

  const [index, setIndex] = useState(0);
  const [draft, setDraft] = useState<Record<number, { self?: string; reg?: string; narrative?: string }>>({});
  const [summary, setSummary] = useState('');
  const [returning, setReturning] = useState(false);
  const [returnReason, setReturnReason] = useState('');

  const applicable = useMemo(() => {
    const allowed = new Set(applicability.map(a => a.principle_number));
    const list = catalogue.filter(p => (allowed.size ? allowed.has(p.principle_number) : true));
    return list.length ? list : catalogue;
  }, [catalogue, applicability]);

  const saved = useMemo(() => new Map(rows.map(r => [r.principle_number, r])), [rows]);
  const current = applicable[index];
  const currentSaved = current ? saved.get(current.principle_number) : undefined;
  const currentDraft = current ? draft[current.principle_number] : undefined;

  // Only the regulator's rating counts as rated (the server completes on the same test).
  const rated = countPfmiRated(applicable.map(p => p.principle_number), saved);
  const completed = assessment?.status === 'completed';
  const pending = assessment?.status === 'pending_approval';
  // Ratings and the summary change only while in progress (the server refuses otherwise).
  const locked = !isPfmiEditable(assessment?.status);
  const applicableRows = applicable.map(p => saved.get(p.principle_number));
  const proposed = pfmiProposedOverall(applicableRows);
  const followUps = applicable.filter(p => pfmiNeedsFollowUp(saved.get(p.principle_number)?.regulatory_score));
  const operatorUnlinked = !!operator && !operator.entity_id;

  const setField = (field: 'self' | 'reg' | 'narrative', value: string) => {
    if (!current) return;
    setDraft(d => ({
      ...d,
      [current.principle_number]: { ...d[current.principle_number], [field]: value },
    }));
  };

  const value = (field: 'self' | 'reg' | 'narrative') => {
    if (currentDraft?.[field] !== undefined) return currentDraft[field] as string;
    if (field === 'self') return currentSaved?.self_score ?? '';
    if (field === 'reg') return currentSaved?.regulatory_score ?? '';
    return currentSaved?.narrative ?? '';
  };

  const saveCurrent = async () => {
    if (!current) return;
    await savePrinciple.mutateAsync({
      principle_number: current.principle_number,
      self_score: value('self') || null,
      regulatory_score: value('reg') || null,
      narrative: value('narrative') || null,
    });
  };

  if (isLoading) {
    return <DashboardLayout><div className="py-20 text-center">
      <Loader2 className="h-6 w-6 animate-spin mx-auto text-muted-foreground" />
    </div></DashboardLayout>;
  }

  if (!assessment) {
    return <DashboardLayout><Card><CardContent className="py-16 text-center text-muted-foreground">
      Assessment not found or you do not have access to it.
    </CardContent></Card></DashboardLayout>;
  }

  // The server allows approve/return for manage_payment_oversight OR approve; the caller picks which one applies.
  const decisionControls = (action: 'manage_payment_oversight' | 'approve') => (
    <div className="space-y-2">
      {returning && (
        <div>
          <Label htmlFor="pfmi-return-reason">Reason for returning</Label>
          <Textarea id="pfmi-return-reason" rows={3} value={returnReason}
            onChange={e => setReturnReason(e.target.value)}
            placeholder="Say what the assessor must correct (at least 10 characters)." />
        </div>
      )}
      <div className="flex flex-wrap gap-2">
        {!returning && (
          <GuardedButton module="prudential_supervision" action={action}
            disabled={approve.isPending || sendBack.isPending}
            onClick={() => approve.mutateAsync().catch(() => undefined)}>
            {approve.isPending
              ? <><Loader2 className="h-4 w-4 mr-2 animate-spin" />Approving…</>
              : <><CheckCircle2 className="h-4 w-4 mr-2" />Approve</>}
          </GuardedButton>
        )}
        {!returning ? (
          <GuardedButton module="prudential_supervision" action={action} variant="outline"
            disabled={approve.isPending} onClick={() => setReturning(true)}>
            <RotateCcw className="h-4 w-4 mr-2" />Return
          </GuardedButton>
        ) : (
          <>
            <GuardedButton module="prudential_supervision" action={action} variant="destructive"
              disabled={returnReason.trim().length < 10 || sendBack.isPending}
              onClick={async () => {
                try {
                  await sendBack.mutateAsync(returnReason.trim());
                  setReturning(false);
                  setReturnReason('');
                } catch { /* message already shown */ }
              }}>
              {sendBack.isPending
                ? <><Loader2 className="h-4 w-4 mr-2 animate-spin" />Returning…</>
                : 'Return to assessor'}
            </GuardedButton>
            <Button variant="ghost" disabled={sendBack.isPending}
              onClick={() => { setReturning(false); setReturnReason(''); }}>
              Cancel
            </Button>
          </>
        )}
      </div>
    </div>
  );

  return (
    <DashboardLayout>
      <div className="space-y-4">
        <div className="flex flex-wrap items-center gap-3">
          <Button variant="ghost" size="sm" onClick={() => navigate('/prudential/payment-systems')}>
            <ArrowLeft className="h-4 w-4 mr-2" />Back to oversight
          </Button>
          <div>
            <h1 className="text-xl font-semibold">PFMI assessment — {operator?.operator_name ?? '—'}</h1>
            <p className="text-xs text-muted-foreground font-mono">
              {assessment.reference} · Assessment year {assessment.assessment_year}
            </p>
          </div>
          <div className="ml-auto flex items-center gap-2">
            <Badge variant="outline">{pfmiStatusLabel(assessment.status)}</Badge>
            {assessment.overall_rating && (
              <Badge variant="outline" className={observanceTone(assessment.overall_rating)}>
                {labelOf(OBSERVANCE_LEVELS, assessment.overall_rating)}
              </Badge>
            )}
          </div>
        </div>

        <Card>
          <CardContent className="p-4 space-y-2">
            <div className="flex justify-between text-xs text-muted-foreground">
              <span>Principles rated</span>
              <span className="font-mono">{rated} / {applicable.length}</span>
            </div>
            <Progress value={applicable.length ? (rated / applicable.length) * 100 : 0} />
          </CardContent>
        </Card>

        <div className="grid gap-4 lg:grid-cols-[240px_1fr]">
          <Card className="h-fit">
            <CardHeader className="pb-2"><CardTitle className="text-sm">Applicable principles</CardTitle></CardHeader>
            <CardContent className="p-2 max-h-[520px] overflow-y-auto space-y-1">
              {applicable.map((p, i) => {
                const r = saved.get(p.principle_number);
                const score = pfmiRegulatorScore(r);
                return (
                  <button key={p.principle_number} onClick={() => setIndex(i)}
                    className={`w-full text-left rounded-md px-2 py-1.5 text-xs hover:bg-muted ${i === index ? 'bg-muted font-medium' : ''}`}>
                    <span className="font-mono mr-1">{p.principle_number}.</span>{p.title}
                    {score && (
                      <Badge variant="outline" className={`ml-1 ${observanceTone(score)}`}>
                        {labelOf(OBSERVANCE_LEVELS, score).charAt(0)}
                      </Badge>
                    )}
                  </button>
                );
              })}
            </CardContent>
          </Card>

          <div className="space-y-4">
            {current && (
              <Card>
                <CardHeader className="pb-2">
                  <CardTitle className="text-base">
                    Principle {current.principle_number} — {current.title}
                  </CardTitle>
                  <p className="text-xs text-muted-foreground">{current.category}</p>
                </CardHeader>
                <CardContent className="space-y-3">
                  <div className="grid gap-3 md:grid-cols-2">
                    <div>
                      <Label>Operator self-assessment</Label>
                      <Select value={value('self') || 'unrated'} disabled={locked}
                        onValueChange={v => setField('self', v === 'unrated' ? '' : v)}>
                        <SelectTrigger><SelectValue /></SelectTrigger>
                        <SelectContent>
                          <SelectItem value="unrated">Not rated</SelectItem>
                          {OBSERVANCE_LEVELS.map(l => <SelectItem key={l.value} value={l.value}>{l.label}</SelectItem>)}
                        </SelectContent>
                      </Select>
                    </div>
                    <div>
                      <Label>Regulatory assessment</Label>
                      <Select value={value('reg') || 'unrated'} disabled={locked}
                        onValueChange={v => setField('reg', v === 'unrated' ? '' : v)}>
                        <SelectTrigger><SelectValue /></SelectTrigger>
                        <SelectContent>
                          <SelectItem value="unrated">Not rated</SelectItem>
                          {OBSERVANCE_LEVELS.map(l => <SelectItem key={l.value} value={l.value}>{l.label}</SelectItem>)}
                        </SelectContent>
                      </Select>
                    </div>
                  </div>
                  <div>
                    <Label>Assessment narrative and evidence</Label>
                    <Textarea rows={5} disabled={locked} value={value('narrative')}
                      onChange={e => setField('narrative', e.target.value)}
                      placeholder="Observations, gaps identified, supporting evidence reviewed…" />
                  </div>
                  <div className="flex flex-wrap gap-2">
                    {!locked && (
                      <GuardedButton module="prudential_supervision" action="edit" size="sm"
                        disabled={savePrinciple.isPending} onClick={saveCurrent}>
                        {savePrinciple.isPending
                          ? <><Loader2 className="h-4 w-4 mr-2 animate-spin" />Saving…</>
                          : <><Save className="h-4 w-4 mr-2" />Save principle</>}
                      </GuardedButton>
                    )}
                    <Button size="sm" variant="outline" disabled={index === 0}
                      onClick={() => setIndex(i => Math.max(0, i - 1))}>
                      <ArrowLeft className="h-4 w-4 mr-2" />Previous
                    </Button>
                    {locked ? (
                      <Button size="sm" variant="outline" disabled={index >= applicable.length - 1}
                        onClick={() => setIndex(i => Math.min(applicable.length - 1, i + 1))}>
                        Next<ArrowRight className="h-4 w-4 ml-2" />
                      </Button>
                    ) : (
                      <GuardedButton module="prudential_supervision" action="edit" size="sm" variant="outline"
                        disabled={index >= applicable.length - 1 || savePrinciple.isPending}
                        onClick={async () => {
                          await saveCurrent();
                          setIndex(i => Math.min(applicable.length - 1, i + 1));
                        }}>
                        Save &amp; next<ArrowRight className="h-4 w-4 ml-2" />
                      </GuardedButton>
                    )}
                    {currentSaved?.followup_note && (
                      <p className="basis-full text-xs text-muted-foreground">{currentSaved.followup_note}</p>
                    )}
                  </div>
                </CardContent>
              </Card>
            )}

            <Card>
              <CardHeader className="pb-2"><CardTitle className="text-base">Assessment conclusion</CardTitle></CardHeader>
              <CardContent className="space-y-3">
                {!locked && assessment.return_reason && (
                  <div className="rounded-md border border-amber-300 bg-amber-50 p-3 text-sm text-amber-900">
                    <p className="font-medium flex items-center gap-2">
                      <RotateCcw className="h-4 w-4" />
                      Returned by {who(assessment.returned_by)} · {formatDateTime(assessment.returned_at)}
                    </p>
                    <p className="mt-1 whitespace-pre-wrap">{assessment.return_reason}</p>
                  </div>
                )}
                <div>
                  <Label>Overall summary</Label>
                  <Textarea rows={4} disabled={locked}
                    value={locked ? (assessment.summary ?? '') : summary}
                    onChange={e => setSummary(e.target.value)}
                    placeholder="Summarise observance, key gaps and required remediation." />
                </div>

                {completed && (
                  <div className="space-y-2">
                    <p className="text-sm text-muted-foreground flex items-center gap-2">
                      <CheckCircle2 className="h-4 w-4 text-emerald-600" />
                      {assessment.approved_at
                        ? <>Approved by {who(assessment.approved_by)} · {formatDateTime(assessment.approved_at)} —</>
                        : <>Completed {formatDateTime(assessment.completed_at)} —</>}
                      {' '}overall rating {labelOf(OBSERVANCE_LEVELS, assessment.overall_rating)}.
                    </p>
                    {assessment.approved_at && followUps.length > 0 && (
                      <div className="rounded-md border p-3">
                        <p className="text-sm font-medium">Follow-up supervisory actions</p>
                        <ul className="mt-1 space-y-1 text-sm text-muted-foreground">
                          {followUps.map(p => (
                            <li key={p.principle_number}>
                              <span className="font-mono mr-1">Principle {p.principle_number}:</span>
                              {saved.get(p.principle_number)?.followup_note ?? 'No follow-up recorded.'}
                            </li>
                          ))}
                        </ul>
                      </div>
                    )}
                  </div>
                )}

                {pending && (
                  <div className="space-y-3">
                    <p className="text-sm text-muted-foreground flex items-center gap-2">
                      <Clock className="h-4 w-4" />
                      Submitted for approval by {who(assessment.submitted_by)} · {formatDateTime(assessment.submitted_at)}.
                      {proposed && <> Proposed overall rating: {labelOf(OBSERVANCE_LEVELS, proposed)}.</>}
                    </p>
                    <p className="text-xs text-muted-foreground">
                      Another officer must approve or return it. Ratings are locked until then.
                      {followUps.length > 0 && !operatorUnlinked && (
                        <> Approval opens {followUps.length} supervisory action{followUps.length === 1 ? '' : 's'},
                        one for each partly or not observed principle.</>
                      )}
                    </p>
                    {operatorUnlinked && followUps.length > 0 && (
                      <p role="alert" className="rounded-md border border-amber-300 bg-amber-50 p-3 text-sm text-amber-900 flex items-start gap-2">
                        <AlertTriangle className="h-4 w-4 mt-0.5 shrink-0" />
                        {PFMI_NO_INSTITUTION_WARNING}
                      </p>
                    )}
                    {/* Same rule as can_act_on_payment_oversight(uid,'approve'): manage_payment_oversight OR approve. */}
                    <PermissionGate module="prudential_supervision" action="manage_payment_oversight"
                      fallback={<PermissionGate module="prudential_supervision" action="approve">{decisionControls('approve')}</PermissionGate>}>
                      {decisionControls('manage_payment_oversight')}
                    </PermissionGate>
                  </div>
                )}

                {!locked && (
                  <GuardedButton module="prudential_supervision" action="edit"
                    disabled={rated < applicable.length || complete.isPending}
                    onClick={() => complete.mutateAsync(summary || undefined)}>
                    {complete.isPending
                      ? <><Loader2 className="h-4 w-4 mr-2 animate-spin" />Submitting…</>
                      : 'Submit for approval'}
                  </GuardedButton>
                )}
                {!locked && rated < applicable.length && (
                  <p className="text-xs text-muted-foreground">
                    Record the regulatory assessment for all {applicable.length} applicable principles before submitting.
                    The operator's self-assessment does not count.
                  </p>
                )}
              </CardContent>
            </Card>
          </div>
        </div>
      </div>
    </DashboardLayout>
  );
}
