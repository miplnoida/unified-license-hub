import { useState, useMemo, useEffect, useRef } from 'react';
import { useParams, useNavigate, useSearchParams } from 'react-router-dom';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Progress } from '@/components/ui/progress';
import { useFormTemplates, useVersionSections, useResolveAppFormVersion } from '@/hooks/useFormTemplates';
import { FormRenderer } from '@/components/form-renderer/FormRenderer';

import { GitBranch } from 'lucide-react';
import { supabase } from '@/integrations/supabase/client';
import { applicationDraftSave } from '@/lib/applicationGovernedOps';
import { useAuth } from '@/contexts/AuthContext';
import { useQueryClient } from '@tanstack/react-query';
import { returnToApplicationsAfterSubmission } from '@/lib/applicationSubmissionNavigation';
import { paymentSubmissionAllowed } from '@/lib/paymentSubmissionAllowed';
import { toast } from 'sonner';
import { isReviewConfirmed, paymentAlreadyMade, reviewConfirmedPatch, reviewClearedPatch, reviewForwardLabel, answersChanged } from '@/lib/applicationPaymentStep';
import { ApplicationReviewBuilder } from '@/components/applications/ApplicationReviewBuilder';
import { markApplicationInProgressIfDraft, isApplicationEditable, isUnderRegulatorReview } from '@/lib/applicationStatus';
import { useReviewSettings } from '@/hooks/useReviewSettings';
import { AttachmentList } from '@/components/shared/AttachmentList';
import { ApplicantFormRequirementsPanel } from '@/components/applications/ApplicantFormRequirementsPanel';
import { LicenseePaymentPanel } from '@/components/applications/LicenseePaymentPanel';
import { resolveApplicationFeeBreakdown } from '@/lib/applicationFeeBreakdown';
import { fetchFeeAssessmentPreview, fetchFeeAssessmentState, num } from '@/lib/fees/assessmentClient';
import {
  ArrowLeft, CheckCircle2, FileText, Loader2,
  ClipboardList, Clock, PlayCircle, Send,
} from 'lucide-react';

const buildPostLicenseViewStateKey = (applicationId: string | undefined) =>
  `postLicenseRegistrationCurrentStep:${applicationId || 'unknown'}`;

type FormStatus = 'not_started' | 'in_progress' | 'completed';

interface FormProgress {
  templateId: string;
  status: FormStatus;
  data: Record<string, any>;
  versionId?: string | null;
}

function ActiveFormFiller({
  templateId,
  initialData,
  saving,
  onSaveDraft,
  onSubmit,
  onChange,
  applicationId,
  versionLocked = false,
  originalData,
  stepStorageKey,
}: {
  templateId: string;
  initialData: Record<string, any>;
  saving: boolean;
  onSaveDraft: (data: Record<string, any>, versionId: string | null) => Promise<void>;
  onSubmit: (data: Record<string, any>, versionId: string | null) => Promise<void>;
  onChange?: (data: Record<string, any>, versionId: string | null) => void;
  applicationId?: string;
  versionLocked?: boolean;
  originalData?: Record<string, any>;
  stepStorageKey?: string;
}) {

  const { data: resolved, isLoading: rLoading, error: rError } = useResolveAppFormVersion(
    applicationId || null,
    templateId,
  );

  const resolvedAny: any = resolved;
  const resolverError: string | null = rError
    ? 'The assigned form version could not be loaded. Please try again or contact support.'
    : (resolvedAny && resolvedAny.error ? resolvedAny.error : null);
  const resolvedVersionId: string | null = (resolvedAny && resolvedAny.version_id) || null;
  const versionLabel: string = (resolvedAny && (resolvedAny.semantic_version || resolvedAny.version_number)) || '';

  const { data: sections = [], isLoading: sLoading } = useVersionSections(resolvedVersionId);

  if (resolverError) {
    return (
      <Card>
        <CardContent className="py-8 text-center text-sm text-destructive">
          {resolverError}
        </CardContent>
      </Card>
    );
  }

  if (rLoading || sLoading || !resolvedVersionId || sections.length === 0) {
    return (
      <Card>
        <CardContent className="py-8 text-center text-muted-foreground">
          <Loader2 className="h-5 w-5 animate-spin mx-auto mb-2" />
          Loading form fields...
        </CardContent>
      </Card>
    );
  }

  return (
    <div className="space-y-3">
      <FormRenderer
        formName=""
        sections={sections}
        initialData={initialData}
        onSaveDraft={(d) => onSaveDraft(d, resolvedVersionId)}
        onSubmit={(d) => onSubmit(d, resolvedVersionId)}
        onChange={onChange ? (d) => onChange(d, resolvedVersionId) : undefined}
        saving={saving}
        applicationId={applicationId}
        showFullTabTitles
        stepStorageKey={stepStorageKey}

        formId={templateId}
        formVersionId={resolvedVersionId}
        submissionId={applicationId || null}
        entityType="post_license_application"
        entityId={applicationId || null}
        originalData={originalData}
      />
    </div>
  );
}

export default function PostLicenseApplicationForms() {
  const { applicationId } = useParams<{ applicationId: string }>();
  const [searchParams] = useSearchParams();
  const navigate = useNavigate();
  const { user } = useAuth();
  const queryClient = useQueryClient();
  const { data: allTemplates = [], isLoading: templatesLoading } = useFormTemplates();
  const postLicenseStepStorageKey = buildPostLicenseViewStateKey(applicationId);

  const [appData, setAppData] = useState<any>(null);
  const [loading, setLoading] = useState(true);
  const [formProgressMap, setFormProgressMap] = useState<Record<string, FormProgress>>({});
  const [activeFormTemplateId, setActiveFormTemplateId] = useState<string | null>(() => {
    try {
      return sessionStorage.getItem(postLicenseStepStorageKey) || null;
    } catch {
      return null;
    }
  });
  const [saving, setSaving] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const liveFormDataRef = useRef<{ data: Record<string, any>; versionId: string | null } | null>(null);

  const handleLiveChange = (data: Record<string, any>, versionId: string | null) => {
    liveFormDataRef.current = { data, versionId };
  };

  const handleExitActiveForm = async () => {
    const live = liveFormDataRef.current;
    const tid = activeFormTemplateId;
    liveFormDataRef.current = null;
    setActiveFormTemplateId(null);
    if (tid && live && Object.keys(live.data || {}).length > 0) {
      try {
        setFormProgressMap(prev => ({
          ...prev,
          [tid]: {
            ...prev[tid],
            status: prev[tid]?.status === 'completed' ? 'completed' : 'in_progress',
            data: live.data,
            versionId: live.versionId,
          },
        }));
        await persistFormsData(tid, live.data, live.versionId);
        toast.success('Draft saved');
      } catch (err) {
        console.error('[PostLicenseApplicationForms] auto-save on back failed', err);
      }
    }
  };
  const [paymentReady, setPaymentReady] = useState(false);
  const [paymentChecking, setPaymentChecking] = useState(false);
  const [showReview, setShowReview] = useState(() => {
    try {
      return sessionStorage.getItem(`${postLicenseStepStorageKey}:review`) === 'true';
    } catch {
      return false;
    }
  });
  // The review declaration is asked once per request: it is saved with the
  // request, a payment already made also proves it, and it is asked again only
  // when answers change afterwards. This tab-only flag is just a fallback.
  const [paymentMade, setPaymentMade] = useState(false);
  const [reviewOpen, setReviewOpen] = useState(false);
  const [reviewAckSession, setReviewAckSession] = useState(() => {
    try {
      return sessionStorage.getItem(`${postLicenseStepStorageKey}:reviewAck`) === 'true';
    } catch {
      return false;
    }
  });
  const reviewAcknowledged = isReviewConfirmed({
    draft: (appData as any)?.data,
    paymentMade,
    sessionFlag: reviewAckSession,
  });
  const { data: reviewSettings } = useReviewSettings();

  useEffect(() => {
    try {
      if (activeFormTemplateId) {
        sessionStorage.setItem(postLicenseStepStorageKey, activeFormTemplateId);
      } else {
        sessionStorage.removeItem(postLicenseStepStorageKey);
      }
      sessionStorage.setItem(`${postLicenseStepStorageKey}:review`, String(showReview));
      sessionStorage.setItem(`${postLicenseStepStorageKey}:reviewAck`, String(reviewAckSession));
    } catch {
      // noop
    }
  }, [postLicenseStepStorageKey, activeFormTemplateId, showReview, reviewAckSession]);


  const serviceName = searchParams.get('service') || '';

  // Load application data
  useEffect(() => {
    if (!applicationId) return;
    let cancelled = false;
    (async () => {
      const { data } = await supabase
        .from('applications')
        .select('*')
        .eq('id', applicationId)
        .single();
      if (!data || cancelled) { setLoading(false); return; }
      setAppData(data);
      const appJson = (data as any).data || {};
      const templateIds: string[] = appJson.form_template_ids || [];
      const formsData: Record<string, any> = appJson.forms_data || {};
      const formVersionIds: Record<string, string> = appJson.form_version_ids || {};

      // Fallback to form_responses for any template missing prefilled data —
      // critical for resubmission edits when applications.data.forms_data
      // didn't capture the latest answers.
      const missing = templateIds.filter(tid => !formsData[tid] || Object.keys(formsData[tid]).length === 0);
      if (missing.length > 0) {
        const { data: respRows } = await supabase
          .from('form_responses' as any)
          .select('template_id, version_id, response_data, submitted_at, updated_at')
          .in('entity_type', ['application', 'post_license_application'])
          .eq('entity_id', applicationId)
          .in('template_id', missing as any);
        const byTpl: Record<string, any> = {};
        for (const r of (respRows as any[]) || []) {
          const cur = byTpl[r.template_id];
          const ts = Date.parse(r.submitted_at || r.updated_at || '') || 0;
          if (!cur || ts > cur.__ts) {
            byTpl[r.template_id] = { ...r, __ts: ts };
          }
        }
        for (const tid of Object.keys(byTpl)) {
          formsData[tid] = byTpl[tid].response_data || {};
          if (byTpl[tid].version_id) formVersionIds[tid] = byTpl[tid].version_id;
        }
      }

      const initial: Record<string, FormProgress> = {};
      templateIds.forEach(tid => {
        const hasData = formsData[tid] && Object.keys(formsData[tid]).length > 0;
        const formStatus: FormStatus = hasData
          ? ((data as any).status === 'draft' ? 'in_progress' : 'completed')
          : 'not_started';
        initial[tid] = {
          templateId: tid,
          status: formStatus,
          data: formsData[tid] || {},
          versionId: formVersionIds[tid] || null,
        };
      });
      if (!cancelled) setFormProgressMap(initial);
      if (!cancelled) setLoading(false);
    })();
    return () => { cancelled = true; };
  }, [applicationId]);

  const matchedTemplates = useMemo(() => {
    if (!appData) return [];
    const appJson = (appData as any).data || {};
    const storedIds: string[] = appJson.form_template_ids || [];

    if (storedIds.length > 0) {
      return allTemplates.filter(t => storedIds.includes(t.id));
    }

    // Fallback: match by service
    const published = allTemplates.filter(t => t.status === 'published' && t.form_type === 'post_license');
    if (serviceName) {
      const serviceId = appJson.service_id;
      if (serviceId) {
        const byService = published.filter(t => t.service_id === serviceId);
        if (byService.length > 0) return byService;
      }
      return published.filter(t => t.service === serviceName);
    }
    const subId = appJson.sub_sector_id;
    const secId = appJson.sector_id;
    if (subId) {
      const bySub = published.filter(t => t.sub_sector_id === subId);
      if (bySub.length > 0) return bySub;
    }
    if (secId) {
      return published.filter(t => t.sector_id === secId);
    }
    return [];
  }, [appData, allTemplates, serviceName]);

  const completedCount = matchedTemplates.filter(t => formProgressMap[t.id]?.status === 'completed').length;
  const allFormsCompleted = matchedTemplates.length > 0 && completedCount === matchedTemplates.length;
  const activeTemplate = matchedTemplates.find(t => t.id === activeFormTemplateId) || null;

  useEffect(() => {
    if (!applicationId || !allFormsCompleted) {
      setPaymentReady(false);
      setPaymentChecking(false);
      return;
    }

    let cancelled = false;

    (async () => {
      setPaymentChecking(true);
      try {
        const [resolvedFees, payRes, stateRes] = await Promise.all([
          resolveApplicationFeeBreakdown(applicationId),
          supabase
            .from('payments')
            .select('status')
            .eq('application_id', applicationId)
            .order('created_at', { ascending: false }),
          // The server's payment summary: an offline declaration with proof also allows submission.
          (supabase as any).rpc('payment_state', { _application_id: applicationId }),
        ]);
        const assessment = await fetchFeeAssessmentState(applicationId);
        const serverFeeDue = assessment.found
          ? num(assessment.outstanding)
          : num((await fetchFeeAssessmentPreview(applicationId))?.assessed_total);

        if (cancelled) return;

        // The server's fee is the amount of record: the screen's own breakdown can miss a fee
        // (for example a renewal-type fee on a renewal service), and must never unlock Submit.
        const totalDue = Math.max(
          resolvedFees.reduce((sum, fee) => sum + Number(fee.amount || 0), 0),
          serverFeeDue,
        );
        const hasSuccessfulPayment = (payRes.data || []).some((payment: any) =>
          ['success', 'paid', 'completed'].includes(String(payment?.status || '').toLowerCase()),
        );

        const submissionEligible = stateRes?.data?.ok === true && stateRes.data.submission_eligible === true;

        setPaymentReady(paymentSubmissionAllowed(stateRes?.data));
        setPaymentMade(hasSuccessfulPayment || paymentAlreadyMade(stateRes?.data));
      } catch {
        // A fee that could not be read is never treated as nothing to pay.
        if (!cancelled) setPaymentReady(false);
      } finally {
        if (!cancelled) setPaymentChecking(false);
      }
    })();

    return () => {
      cancelled = true;
    };
  }, [applicationId, allFormsCompleted]);

  const getFormStatusBadge = (status: FormStatus) => {
    switch (status) {
      case 'completed':
        return <Badge variant="approved" className="gap-1"><CheckCircle2 className="h-3 w-3" /> Completed</Badge>;
      case 'in_progress':
        return <Badge variant="pending" className="gap-1"><Clock className="h-3 w-3" /> In Progress</Badge>;
      default:
        return <Badge variant="outline" className="gap-1"><Clock className="h-3 w-3" /> Not Started</Badge>;
    }
  };

  const handleStartForm = (templateId: string) => {
    setActiveFormTemplateId(templateId);
    setFormProgressMap(prev => ({
      ...prev,
      [templateId]: {
        ...prev[templateId],
        status: prev[templateId]?.status === 'completed' ? 'completed' : 'in_progress',
      },
    }));
  };

  const persistFormsData = async (
    templateId: string,
    data: Record<string, any>,
    versionId: string | null,
  ) => {
    if (!applicationId || !appData) return;
    const appJson = (appData as any).data || {};
    const existingFormsData = appJson.forms_data || {};
    const existingVersionIds = appJson.form_version_ids || {};
    const updatedFormsData = { ...existingFormsData, [templateId]: data };
    const updatedVersionIds = versionId
      ? { ...existingVersionIds, [templateId]: versionId }
      : existingVersionIds;
    // Answers changed after the declaration was accepted: ask for it once more.
    const reviewPatch = reviewAcknowledged && answersChanged(existingFormsData[templateId], data)
      ? reviewClearedPatch()
      : {};
    if ('review_reconfirm_required' in reviewPatch) setReviewAckSession(false);
    await applicationDraftSave({
      applicationId,
      // Only this form's answers are sent: the server merges them and keeps the rest,
      // so a save can never write back an older copy of the declaration.
      data: {
        forms_data: { [templateId]: data },
        form_version_ids: versionId ? { [templateId]: versionId } : {},
        ...reviewPatch,
      } as any,
    });
    await markApplicationInProgressIfDraft(applicationId);
    setAppData((prev: any) => ({
      ...prev,
      status: prev?.status === 'draft' ? 'in_progress' : prev?.status,
      data: { ...appJson, forms_data: updatedFormsData, form_version_ids: updatedVersionIds, ...reviewPatch },
    }));
  };

  /** Saves the accepted declaration with the request so it is not asked again. */
  const confirmReview = async () => {
    setReviewOpen(false);
    if (reviewAcknowledged) return;
    if (!allFormsCompleted) {
      toast.info('Complete all forms before continuing to payment.');
      return;
    }
    const patch = reviewConfirmedPatch();
    setReviewAckSession(true);
    setAppData((prev: any) => (prev ? { ...prev, data: { ...(prev.data || {}), ...patch } } : prev));
    if (!applicationId) return;
    try {
      await applicationDraftSave({ applicationId, data: patch as any });
    } catch (err) {
      // The acceptance still holds in this tab; it is asked again only in a new session.
      console.warn('[PostLicenseApplicationForms] could not save review confirmation', err);
    }
  };

  const handleFormSaveDraft = async (data: Record<string, any>, versionId: string | null) => {
    if (!activeFormTemplateId) return;
    setSaving(true);
    try {
      await persistFormsData(activeFormTemplateId, data, versionId);
      setFormProgressMap(prev => ({
        ...prev,
        [activeFormTemplateId]: { ...prev[activeFormTemplateId], status: 'in_progress', data, versionId },
      }));
      toast.success('Draft saved');
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'The form could not be saved. Please try again.');
    } finally {
      setSaving(false);
    }
  };

  const handleFormSubmit = async (data: Record<string, any>, versionId: string | null) => {
    if (!activeFormTemplateId) return;
    setSaving(true);
    try {
      await persistFormsData(activeFormTemplateId, data, versionId);
      setFormProgressMap(prev => ({
        ...prev,
        [activeFormTemplateId]: { ...prev[activeFormTemplateId], status: 'completed', data, versionId },
      }));
      toast.success('Form completed!');
      setActiveFormTemplateId(null);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'The form could not be completed. Please try again.');
    } finally {
      setSaving(false);
    }
  };

  const handleSubmitApplication = async () => {
    if (!applicationId || !allFormsCompleted) return;
    if (paymentChecking) return;
    if (!paymentReady) {
      toast.error('Complete payment before submitting this application.');
      return;
    }
    setSubmitting(true);
    try {
      const { data, error } = await supabase.functions.invoke('verify-and-submit', {
        body: { application_id: applicationId },
      });
      if (error) throw error;
      if (data?.error) {
        toast.error(data.error);
        return;
      }
      try {
        sessionStorage.removeItem(postLicenseStepStorageKey);
        sessionStorage.removeItem(`${postLicenseStepStorageKey}:review`);
        sessionStorage.removeItem(`${postLicenseStepStorageKey}:reviewAck`);

      } catch {
        // noop
      }
      toast.success(data?.message || 'Application submitted successfully!');
      returnToApplicationsAfterSubmission(navigate, queryClient);
    } catch (err: any) {
      toast.error('Submission failed: ' + (err.message || 'Unknown error'));
    } finally {
      setSubmitting(false);
    }
  };

  if (loading || templatesLoading) {
    return (
      <DashboardLayout>
        <div className="flex items-center justify-center py-20">
          <Loader2 className="h-6 w-6 animate-spin text-muted-foreground" />
        </div>
      </DashboardLayout>
    );
  }

  const originalFormsData: Record<string, Record<string, any>> | undefined =
    (appData?.data as any)?.original_forms_data || undefined;
  const isRenewalApplication: boolean = !!(appData?.data as any)?.is_renewal;
  const legacyRenewalFallback: boolean = !!(appData?.data as any)?.legacy_renewal_fallback;
  const hasRenewalDiff =
    isRenewalApplication && !!originalFormsData && Object.keys(originalFormsData).length > 0;

  if (activeFormTemplateId && activeTemplate) {
    return (
      <DashboardLayout>
        <div className="max-w-4xl mx-auto space-y-6">
          <div className="flex items-center gap-4">
            <Button variant="ghost" size="icon" onClick={handleExitActiveForm}>
              <ArrowLeft className="h-5 w-5" />
            </Button>
            <div>
              <h1 className="text-xl font-bold text-foreground">{activeTemplate.name}</h1>
              <p className="text-muted-foreground text-sm">Complete this form and submit</p>
            </div>
          </div>
          {hasRenewalDiff && (
            <div className="rounded-md border border-yellow-400 bg-yellow-50 dark:bg-yellow-950/30 px-3 py-2 text-xs text-yellow-900 dark:text-yellow-200">
              Yellow fields were changed from the original approved application.
            </div>
          )}
          <ActiveFormFiller
            templateId={activeTemplate.id}
            initialData={formProgressMap[activeTemplate.id]?.data || {}}
            saving={saving}
            onSaveDraft={handleFormSaveDraft}
            onSubmit={handleFormSubmit}
            onChange={handleLiveChange}
            applicationId={applicationId}
            versionLocked={formProgressMap[activeTemplate.id]?.status === 'completed'}
            originalData={hasRenewalDiff ? originalFormsData?.[activeTemplate.id] : undefined}
            stepStorageKey={`${postLicenseStepStorageKey}:form:${activeTemplate.id}`}

          />
        </div>
      </DashboardLayout>
    );
  }

  return (
    <DashboardLayout>
      <div className="max-w-4xl mx-auto space-y-6">
        <div className="flex items-center gap-4">
          <Button variant="ghost" size="icon" onClick={() => navigate(-1)}>
            <ArrowLeft className="h-5 w-5" />
          </Button>
          <div>
            <h1 className="text-2xl font-bold text-foreground">Application Forms</h1>
            <p className="text-muted-foreground">Application ID: {applicationId?.substring(0, 8).toUpperCase()}</p>
          </div>
        </div>

        {hasRenewalDiff && (
          <div className="rounded-md border border-yellow-400 bg-yellow-50 dark:bg-yellow-950/30 px-3 py-2 text-xs text-yellow-900 dark:text-yellow-200">
            This is a renewal. The forms are prefilled with values from your original approved application. Yellow fields indicate changes made compared to the original approved application.
          </div>
        )}

        {isRenewalApplication && legacyRenewalFallback && (
          <div className="rounded-md border border-amber-400 bg-amber-50 dark:bg-amber-950/30 px-3 py-2 text-xs text-amber-900 dark:text-amber-200">
            Original approved application could not be located. This renewal is using the standard renewal form.
          </div>
        )}



        <Card className="border-primary/20 bg-primary/5">
          <CardContent className="p-4">
            <div className="flex items-center justify-between mb-2">
              <div className="flex items-center gap-2">
                <ClipboardList className="h-5 w-5 text-primary" />
                <span className="font-semibold text-foreground">Form Completion Progress</span>
              </div>
              <span className="text-sm font-medium text-foreground">
                {completedCount} / {matchedTemplates.length} Completed
              </span>
            </div>
            <Progress value={matchedTemplates.length > 0 ? (completedCount / matchedTemplates.length) * 100 : 0} className="h-2" />
            {!allFormsCompleted && (
              <p className="text-xs text-muted-foreground mt-2">
                Complete all forms below to submit your application.
              </p>
            )}
          </CardContent>
        </Card>

        {/* Server-reported status of each required form (same wording the regulator sees) */}
        {applicationId && (
          <ApplicantFormRequirementsPanel
            applicationId={applicationId}
            linkableTemplateIds={matchedTemplates.map((t) => t.id)}
            hideWhenClear
          />
        )}

        {/* Uploaded Documents (visible to applicant + admin) */}
        {applicationId && (
          <Card>
            <CardHeader className="pb-3">
              <CardTitle className="text-base flex items-center gap-2">
                <FileText className="h-4 w-4 text-primary" /> Uploaded Documents
              </CardTitle>
              <CardDescription>All documents attached to this application — including those uploaded inside form fields.</CardDescription>
            </CardHeader>
            <CardContent>
              <AttachmentList
                entityType="application"
                entityId={applicationId}
                includeFormFields
                canRemove={!!user && appData?.applicant_id === user.id && isApplicationEditable(appData?.status) && !isUnderRegulatorReview(appData)}
                emptyText="No documents uploaded yet. Documents you attach inside form fields will appear here."
              />
            </CardContent>
          </Card>
        )}

        {matchedTemplates.length === 0 ? (
          <div className="text-center py-12 text-muted-foreground">
            No published forms have been configured for this application yet.
          </div>
        ) : (
          <>
            {matchedTemplates.map((tmpl, idx) => {
              const fp = formProgressMap[tmpl.id];
              const status: FormStatus = fp?.status || 'not_started';
              return (
                <Card key={tmpl.id} className={`transition-shadow hover:shadow-md ${activeFormTemplateId === tmpl.id ? 'border-primary ring-2 ring-primary/30 bg-primary/5' : status === 'completed' ? 'border-emerald-200 bg-emerald-50/30' : ''}`}>
                  <CardHeader className="pb-3">
                    <div className="flex items-center justify-between">
                      <div className="flex items-center gap-2">
                        <span className="flex items-center justify-center w-7 h-7 rounded-full bg-primary/10 text-primary text-sm font-bold">
                          {idx + 1}
                        </span>
                        <CardTitle className="text-base">{tmpl.name}</CardTitle>
                      </div>
                      {getFormStatusBadge(status)}
                    </div>
                    {tmpl.description && (
                      <CardDescription className="ml-9">{tmpl.description}</CardDescription>
                    )}
                  </CardHeader>
                  <CardContent className="pt-0">
                    <div className="flex items-center justify-between ml-9">
                      <div className="flex flex-wrap gap-1.5">
                        {tmpl.sector && <Badge variant="outline" className="text-[10px] px-1.5 py-0">{tmpl.sector}</Badge>}
                        {tmpl.service && <Badge variant="outline" className="text-[10px] px-1.5 py-0">{tmpl.service}</Badge>}
                      </div>
                      <Button
                        size="sm"
                        variant={status === 'completed' ? 'outline' : 'default'}
                        onClick={() => handleStartForm(tmpl.id)}
                      >
                        {status === 'completed' ? (
                          <><CheckCircle2 className="h-4 w-4 mr-1" /> Review</>
                        ) : status === 'in_progress' ? (
                          <><PlayCircle className="h-4 w-4 mr-1" /> Continue</>
                        ) : (
                          <><FileText className="h-4 w-4 mr-1" /> Start</>
                        )}
                      </Button>
                    </div>
                  </CardContent>
                </Card>
              );
            })}

            {/* When review is disabled in settings, payment stays on this screen before Submit */}
            {applicationId && allFormsCompleted && reviewSettings?.application_review_enabled === false && (
              <LicenseePaymentPanel
                applicationId={applicationId}
                canPay={['draft', 'in_progress'].includes((appData?.status || '').toLowerCase())}
                submissionAllowed={paymentReady}
                    onPaid={() => { setPaymentReady(true); void queryClient.invalidateQueries({ queryKey: ['application-action-states'] }); }}
              />
            )}

            {!showReview && completedCount > 0 && !allFormsCompleted && (
              <div className="flex justify-end pt-4 border-t">
                <Button size="lg" variant="outline" onClick={() => { setReviewOpen(false); setShowReview(true); }}>
                  <CheckCircle2 className="h-4 w-4 mr-2" /> Review Entered Data
                </Button>
              </div>
            )}

            {allFormsCompleted && !showReview && (
              <div className="flex justify-end pt-4 border-t gap-2">
                <Button data-rbac="application_management.edit"
                  size="lg"
                  onClick={() => { setReviewOpen(false); setShowReview(true); }}
                  disabled={submitting}
                >
                  <CheckCircle2 className="h-4 w-4 mr-2" /> Review Application
                </Button>
                {reviewSettings?.application_review_enabled === false && (
                  <Button size="lg" onClick={handleSubmitApplication} disabled={submitting || paymentChecking || !paymentReady}>
                    {submitting ? (
                      <><Loader2 className="h-4 w-4 mr-2 animate-spin" /> Submitting...</>
                    ) : (
                      <><Send className="h-4 w-4 mr-2" /> Submit Application</>
                    )}
                  </Button>
                )}
              </div>
            )}

            {(allFormsCompleted || completedCount > 0) && showReview && (!reviewAcknowledged || reviewOpen || !allFormsCompleted) && (
              <div className="space-y-4 pt-4 border-t">
                <ApplicationReviewBuilder
                  templates={matchedTemplates.map(t => ({ id: t.id, name: t.name }))}
                  formProgressMap={formProgressMap}
                  versionIdByTemplate={{
                    ...((appData?.data?.form_version_ids || {}) as Record<string, string>),
                    ...(Object.fromEntries(
                      Object.entries(formProgressMap).flatMap(([templateId, progress]) => (
                        progress?.versionId ? [[templateId, progress.versionId]] : []
                      ))
                    ) as Record<string, string>),
                  }}
                  originalFormsData={hasRenewalDiff ? originalFormsData : undefined}
                  mode={reviewSettings?.review_mode || 'readonly'}
                  loading={submitting}
                  onEdit={(idx) => {
                    const tmpl = matchedTemplates[idx];
                    if (tmpl) {
                      setShowReview(false);
                      setActiveFormTemplateId(tmpl.id);
                    }
                  }}
                  title="Review Your Application"
                  description="Please review all entered information. Payment and final submission come next."
                  acknowledged={reviewAcknowledged}
                  acknowledgedAt={(appData as any)?.data?.review_confirmed_at || null}
                  proceedLabel={reviewAcknowledged ? reviewForwardLabel(paymentReady) : 'Confirm & Proceed'}
                  onAcknowledge={() => void confirmReview()}
                />
                <div className="flex justify-start">
                  <Button variant="outline" onClick={() => setShowReview(false)}>
                    <ArrowLeft className="h-4 w-4 mr-2" /> Back to Forms
                  </Button>
                </div>
              </div>
            )}

            {/* Step 2 of review: payment, then final submission */}
            {showReview && reviewAcknowledged && !reviewOpen && allFormsCompleted && (
              <div className="space-y-4 pt-4 border-t">
                <Card className="border-primary/20 bg-primary/5">
                  <CardContent className="p-4 text-sm text-foreground">
                    Review confirmed. Complete the payment below, then submit your application.
                  </CardContent>
                </Card>

                {applicationId && (
                  <LicenseePaymentPanel
                    applicationId={applicationId}
                    canPay={['draft', 'in_progress'].includes((appData?.status || '').toLowerCase())}
                    submissionAllowed={paymentReady}
                    onPaid={() => { setPaymentReady(true); void queryClient.invalidateQueries({ queryKey: ['application-action-states'] }); }}
                  />
                )}

                {!paymentChecking && !paymentReady && (
                  <p className="text-xs text-muted-foreground">
                    Submission becomes available once the outstanding fee is paid.
                  </p>
                )}

                <div className="flex flex-wrap items-center justify-between gap-2">
                  <Button variant="outline" onClick={() => setReviewOpen(true)}>
                    <ArrowLeft className="h-4 w-4 mr-2" /> Back to Review
                  </Button>
                  <Button
                    size="lg"
                    onClick={handleSubmitApplication}
                    disabled={submitting || paymentChecking || !paymentReady}
                  >
                    {submitting ? (
                      <><Loader2 className="h-4 w-4 mr-2 animate-spin" /> Submitting...</>
                    ) : (
                      <><Send className="h-4 w-4 mr-2" /> Submit Application</>
                    )}
                  </Button>
                </div>
              </div>
            )}

          </>
        )}
      </div>
    </DashboardLayout>
  );
}
