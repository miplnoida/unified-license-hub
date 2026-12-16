import { useEffect, useState } from 'react';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Separator } from '@/components/ui/separator';
import { Gavel, Loader2, AlertTriangle } from 'lucide-react';
import { useNavigate, useSearchParams } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/contexts/AuthContext';
import { useLicenseAppeals, type LicenseAppeal } from '@/hooks/useLicenseAppeals';
import {
  appealDeadlineFor, appealDecisionMeta, appealStatusMeta,
  daysRemaining, formatAppealDate, formatAppealDateTime, partitionAppealRecords,
} from '@/lib/licenseAppeals';
import { AppealTimeline } from '@/components/appeals/AppealTimeline';
import { LodgeAppealDialog } from '@/components/appeals/LodgeAppealDialog';

interface RefusedApplication {
  id: string;
  application_number: string;
  rejected_at: string | null;
  updated_at: string | null;
  regulator_id: string | null;
}

/** Applicant-facing list of appeals they have lodged, with live status and history. */
export default function MyAppeals() {
  const navigate = useNavigate();
  const [searchParams, setSearchParams] = useSearchParams();
  const { user } = useAuth();
  const { data: appeals, isLoading } = useLicenseAppeals();
  const [expanded, setExpanded] = useState<string | null>(null);
  const [refused, setRefused] = useState<RefusedApplication[]>([]);
  const [loadingRefused, setLoadingRefused] = useState(true);
  const [refusedError, setRefusedError] = useState<string | null>(null);
  const [refusedRetryKey, setRefusedRetryKey] = useState(0);
  const [lodgeFor, setLodgeFor] = useState<RefusedApplication | null>(null);

  useEffect(() => {
    let cancelled = false;
    const load = async () => {
      if (!user?.id) { setLoadingRefused(false); return; }
      setLoadingRefused(true);
      setRefusedError(null);
      const { data, error } = await supabase
        .from('applications')
        .select('id, application_number, rejected_at, updated_at, regulator_id')
        .eq('applicant_id', user.id)
        .eq('status', 'rejected')
        .order('updated_at', { ascending: false });
      if (cancelled) return;
      if (error) {
        setRefused([]);
        setRefusedError('We could not check which applications are eligible for appeal. Please try again.');
        setLoadingRefused(false);
        return;
      }
      setRefused((data || []) as unknown as RefusedApplication[]);
      setLoadingRefused(false);
    };
    void load();
    return () => { cancelled = true; };
  }, [user?.id, refusedRetryKey]);

  const { currentAppeals, appealable, historyAppeals, lapsed } = partitionAppealRecords(appeals || [], refused);
  const busy = isLoading || loadingRefused;
  const tab = searchParams.get('tab') === 'history' ? 'history' : 'current';
  const setTab = (value: string) =>
    setSearchParams((prev) => {
      const next = new URLSearchParams(prev);
      if (value === 'history') next.set('tab', 'history');
      else next.delete('tab');
      return next;
    }, { replace: true });

  const appealIds = (appeals || []).map((a) => a.application_id).sort();
  const { data: applicationNumbers } = useQuery({
    queryKey: ['my-appeals', 'application-numbers', appealIds],
    queryFn: async (): Promise<Record<string, string>> => {
      const { data, error } = await supabase
        .from('applications')
        .select('id, application_number')
        .in('id', appealIds);
      if (error) throw error;
      return Object.fromEntries((data || []).map((r) => [r.id, r.application_number]));
    },
    enabled: appealIds.length > 0,
    staleTime: 300_000,
  });

  const renderAppeal = (a: LicenseAppeal) => {
    const status = appealStatusMeta(a.status);
    const decision = appealDecisionMeta(a.decision);
    const isOpen = expanded === a.id;
    const applicationNumber = applicationNumbers?.[a.application_id];
    return (
      <Card key={a.id}>
        <CardContent className="pt-6 space-y-3">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div className="flex flex-wrap items-center gap-2">
              <span className="font-mono text-sm font-medium">{a.appeal_reference}</span>
              <Badge variant="outline" className={status.className}>{status.label}</Badge>
              {decision && <Badge variant="outline" className={decision.className}>{decision.label}</Badge>}
            </div>
            <Button variant="ghost" size="sm" onClick={() => setExpanded(isOpen ? null : a.id)}>
              {isOpen ? 'Hide details' : 'View details'}
            </Button>
          </div>
          <div className="grid gap-3 sm:grid-cols-4 text-sm">
            <div><p className="text-xs text-muted-foreground">Application</p><p className="font-mono">{applicationNumber || '—'}</p></div>
            <div><p className="text-xs text-muted-foreground">Lodged</p><p>{formatAppealDateTime(a.filed_at)}</p></div>
            <div><p className="text-xs text-muted-foreground">Hearing</p><p>{formatAppealDate(a.hearing_date)}</p></div>
            <div><p className="text-xs text-muted-foreground">Decided</p><p>{formatAppealDate(a.decided_at)}</p></div>
          </div>
          {isOpen && (
            <>
              <Separator />
              <div className="space-y-3 text-sm">
                <div>
                  <p className="text-xs text-muted-foreground">Grounds of appeal</p>
                  <p className="whitespace-pre-wrap">{a.grounds}</p>
                </div>
                {a.relief_sought && (
                  <div>
                    <p className="text-xs text-muted-foreground">Outcome sought</p>
                    <p className="whitespace-pre-wrap">{a.relief_sought}</p>
                  </div>
                )}
                {a.decision_rationale && (
                  <div>
                    <p className="text-xs text-muted-foreground">Decision rationale</p>
                    <p className="whitespace-pre-wrap">{a.decision_rationale}</p>
                  </div>
                )}
                <div>
                  <p className="text-xs font-medium text-muted-foreground mb-2">History</p>
                  <AppealTimeline appealId={a.id} />
                </div>
                <Button
                  variant="outline"
                  size="sm"
                  onClick={() => navigate(`/applications/${a.application_id}`)}
                >
                  Open related application
                </Button>
              </div>
            </>
          )}
        </CardContent>
      </Card>
    );
  };

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <PageHeader
          title="My Appeals"
          description="Appeals you have lodged against licensing decisions, and how they are progressing."
        />

        {busy ? (
          <div className="flex items-center gap-2 text-sm text-muted-foreground py-10 justify-center">
            <Loader2 className="h-4 w-4 animate-spin" /> Loading appeals…
          </div>
        ) : (
          <Tabs value={tab} onValueChange={setTab} className="space-y-4">
            <TabsList>
              <TabsTrigger value="current">Current ({currentAppeals.length + appealable.length})</TabsTrigger>
              <TabsTrigger value="history">History ({historyAppeals.length + lapsed.length})</TabsTrigger>
            </TabsList>

            {refusedError && (
              <Card className="border-destructive/40">
                <CardContent className="flex flex-wrap items-center justify-between gap-3 py-4">
                  <div className="flex items-center gap-2 text-sm text-destructive">
                    <AlertTriangle className="h-4 w-4 shrink-0" />
                    <span>{refusedError}</span>
                  </div>
                  <Button variant="outline" size="sm" onClick={() => setRefusedRetryKey((key) => key + 1)}>
                    Try again
                  </Button>
                </CardContent>
              </Card>
            )}

            <TabsContent value="current" className="space-y-4">
              {appealable.length > 0 && (
                <Card className="border-amber-200">
                  <CardHeader className="pb-3">
                    <CardTitle className="flex items-center gap-2 text-base">
                      <Gavel className="h-4 w-4 text-amber-600" />
                      Applications you can appeal
                    </CardTitle>
                  </CardHeader>
                  <CardContent className="space-y-3">
                    {appealable.map((app) => {
                      const deadline = appealDeadlineFor(app.rejected_at || app.updated_at);
                      const remaining = daysRemaining(deadline);
                      return (
                        <div
                          key={app.id}
                          className="flex flex-wrap items-center justify-between gap-3 rounded-md border p-3"
                        >
                          <div className="space-y-1">
                            <p className="font-mono text-sm font-medium">{app.application_number}</p>
                            <p className="text-xs text-muted-foreground">
                              Refused on {formatAppealDate(app.rejected_at || app.updated_at)}
                            </p>
                            {deadline && (
                              <p className="flex items-center gap-1 text-xs text-amber-700">
                                <AlertTriangle className="h-3 w-3" />
                                {`${remaining} day${remaining === 1 ? '' : 's'} left — deadline ${formatAppealDate(deadline.toISOString())}`}
                              </p>
                            )}
                          </div>
                          <div className="flex items-center gap-2">
                            <Button variant="outline" size="sm" onClick={() => navigate(`/applications/${app.id}`)}>
                              View application
                            </Button>
                            <Button size="sm" onClick={() => setLodgeFor(app)}>
                              <Gavel className="h-4 w-4 mr-2" />
                              Lodge an appeal
                            </Button>
                          </div>
                        </div>
                      );
                    })}
                  </CardContent>
                </Card>
              )}
              {currentAppeals.map(renderAppeal)}
              {!currentAppeals.length && !appealable.length && !refusedError && (
                <p className="py-8 text-center text-sm text-muted-foreground">Nothing in progress.</p>
              )}
            </TabsContent>

            <TabsContent value="history" className="space-y-4">
              {historyAppeals.map(renderAppeal)}
              {lapsed.map((app) => {
                const deadline = appealDeadlineFor(app.rejected_at || app.updated_at);
                return (
                  <Card key={app.id}>
                    <CardContent className="flex flex-wrap items-center justify-between gap-3 py-4">
                      <div className="space-y-1">
                        <div className="flex flex-wrap items-center gap-2">
                          <span className="font-mono text-sm font-medium">{app.application_number}</span>
                          <Badge variant="outline" className="bg-slate-100 text-slate-600 border border-slate-200">
                            Not appealed
                          </Badge>
                        </div>
                        <p className="text-xs text-muted-foreground">
                          Refused on {formatAppealDate(app.rejected_at || app.updated_at)}
                          {deadline ? ` · Appeal window closed on ${formatAppealDate(deadline.toISOString())}` : ''}
                        </p>
                      </div>
                      <Button variant="outline" size="sm" onClick={() => navigate(`/applications/${app.id}`)}>
                        View application
                      </Button>
                    </CardContent>
                  </Card>
                );
              })}
              {!historyAppeals.length && !lapsed.length && !refusedError && (
                <p className="py-8 text-center text-sm text-muted-foreground">No history yet.</p>
              )}
            </TabsContent>
          </Tabs>
        )}

        {lodgeFor && (
          <LodgeAppealDialog
            open={!!lodgeFor}
            onOpenChange={(o) => { if (!o) setLodgeFor(null); }}
            applicationId={lodgeFor.id}
            applicationNumber={lodgeFor.application_number}
            regulatorId={lodgeFor.regulator_id}
            deadline={appealDeadlineFor(lodgeFor.rejected_at || lodgeFor.updated_at)}
            onLodged={() => setLodgeFor(null)}
          />
        )}
      </div>
    </DashboardLayout>
  );
}
