import { useState, useMemo, useEffect } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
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
import { toast } from 'sonner';
import { useFormAnswerAutosave } from '@/hooks/useFormAnswerAutosave';
import { ApplicationReviewBuilder } from '@/components/applications/ApplicationReviewBuilder';
import { useReviewSettings } from '@/hooks/useReviewSettings';
import { AttachmentList } from '@/components/shared/AttachmentList';
import { ApplicantFormRequirementsPanel } from '@/components/applications/ApplicantFormRequirementsPanel';
import { markApplicationInProgressIfDraft, isUnderRegulatorReview } from '@/lib/applicationStatus';
import {
  ArrowLeft, ArrowRight, CheckCircle2, FileText, Loader2,
  ClipboardList, Clock, PlayCircle, Send,
} from 'lucide-react';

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
  applicationId,
  versionLocked = false,
  stepStorageKey,
  onChange,
}: {
  templateId: string;
  initialData: Record<string, any>;
  saving: boolean;
  onSaveDraft: (data: Record<string, any>, versionId: string | null) => Promise<void>;
  onSubmit: (data: Record<string, any>, versionId: string | null) => Promise<void>;
  applicationId?: string;
  versionLocked?: boolean;
  stepStorageKey?: string;
  onChange?: (data: Record<string, any>, versionId: string | null) => void;
}) {

  // Backend resolver decides which version to use and pins it on first call.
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
        entityType="application"
        entityId={applicationId || null}
      />
    </div>
  );
}


export default function ApplicationForms() {
  const { applicationId } = useParams<{ applicationId: string }>();
  const navigate = useNavigate();
  const { user } = useAuth();
  const { data: allTemplates = [], isLoading: templatesLoading } = useFormTemplates();

  const [appData, setAppData] = useState<any>(null);
  const [loading, setLoading] = useState(true);
  const [formProgressMap, setFormProgressMap] = useState<Record<string, FormProgress>>({});
  const [activeFormTemplateId, setActiveFormTemplateId] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [showReview, setShowReview] = useState(false);
  const { data: reviewSettings } = useReviewSettings();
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
      // Submitted applications advanced by the workflow keep `in_progress`;
      // they are under regulator review, so open the read-only record instead.
      if (isUnderRegulatorReview(data as any)) {
        navigate(`/applications/${applicationId}`, { replace: true });
        return;
      }
      setAppData(data);
      const appJson = (data as any).data || {};
      const templateIds: string[] = appJson.form_template_ids || [];
      const formsData: Record<string, any> = appJson.forms_data || {};
      const formVersionIds: Record<string, string> = appJson.form_version_ids || {};

      // Recover any responses that were saved into form_responses but never
      // merged back into applications.data.forms_data (e.g. older drafts or
      // partial saves before resubmission). This ensures the form is always
      // prefilled with the licensee's most recent answers.
      const missing = templateIds.filter(tid => !formsData[tid] || Object.keys(formsData[tid]).length === 0);
      if (missing.length > 0) {
        const { data: respRows } = await supabase
          .from('form_responses' as any)
          .select('template_id, version_id, response_data, submitted_at, updated_at')
          .eq('entity_type', 'application')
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
      if (!cancelled) {
        setFormProgressMap(initial);
        setLoading(false);
      }
    })();
    return () => { cancelled = true; };
  }, [applicationId]);

  // Matched templates from application data or dynamic matching
  const matchedTemplates = useMemo(() => {
    if (!appData) return [];
    const appJson = (appData as any).data || {};
    const storedIds: string[] = appJson.form_template_ids || [];

    if (storedIds.length > 0) {
      return allTemplates.filter(t => storedIds.includes(t.id));
    }

    // Fallback: dynamic matching by category/sub-sector/sector
    const catId = appJson.category_id;
    const subId = appJson.sub_sector_id;
    const secId = appJson.sector_id;
    const published = allTemplates.filter(t => t.status === 'published' && (t.form_type === 'pre_license' || t.form_type === 'application'));
    if (catId) {
      const byCategory = published.filter(t => t.category_id === catId);
      if (byCategory.length > 0) return byCategory;
    }
    if (subId) {
      const bySub = published.filter(t => t.sub_sector_id === subId && !t.category_id);
      if (bySub.length > 0) return bySub;
    }
    if (secId) {
      return published.filter(t => t.sector_id === secId && !t.sub_sector_id && !t.category_id);
    }
    return [];
  }, [appData, allTemplates]);

  const completedCount = matchedTemplates.filter(t => formProgressMap[t.id]?.status === 'completed').length;
  const allFormsCompleted = matchedTemplates.length > 0 && completedCount === matchedTemplates.length;

  const activeTemplate = matchedTemplates.find(t => t.id === activeFormTemplateId) || null;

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
    markCompleted: boolean,
    versionId: string | null,
  ) => {
    if (!applicationId || !appData) return;

    // Always merge onto the CURRENT server snapshot, never a stale in-memory
    // copy — otherwise a long editing session (e.g. after an RFI) can write
    // back older sibling form values.
    const { data: freshRow, error: freshErr } = await supabase
      .from('applications')
      .select('data')
      .eq('id', applicationId)
      .maybeSingle();
    if (freshErr) throw new Error(freshErr.message);

    const appJson = ((freshRow as any)?.data ?? (appData as any).data ?? {}) as Record<string, any>;
    const existingFormsData = appJson.forms_data || {};
    const existingVersionIds = appJson.form_version_ids || {};
    const updatedFormsData = { ...existingFormsData, [templateId]: data };
    const updatedVersionIds = versionId
      ? { ...existingVersionIds, [templateId]: versionId }
      : existingVersionIds;

    // `.select()` lets us detect a write that matched no row (permission /
    // status gate) instead of showing a false "saved" confirmation.
    await applicationDraftSave({
      applicationId,
      data: {
        ...appJson,
        forms_data: updatedFormsData,
        form_version_ids: updatedVersionIds,
      } as any,
    });

    await markApplicationInProgressIfDraft(applicationId);

    setAppData((prev: any) => ({
      ...prev,
      status: prev?.status === 'draft' ? 'in_progress' : prev?.status,
      data: { ...appJson, forms_data: updatedFormsData, form_version_ids: updatedVersionIds },
    }));
  };

  // Typed answers are kept even when the form is left without Save Draft.
  const answerAutosave = useFormAnswerAutosave({
    applicationId,
    templateId: activeFormTemplateId,
    storedAnswers: activeFormTemplateId ? formProgressMap[activeFormTemplateId]?.data : undefined,
    write: (target, answers) => persistFormsData(target.templateId, answers, false, target.versionId),
    onLeft: (templateId, answers) => setFormProgressMap(prev => (prev[templateId]
      ? {
          ...prev,
          [templateId]: {
            ...prev[templateId],
            data: answers,
            status: prev[templateId].status === 'not_started' ? 'in_progress' : prev[templateId].status,
          },
        }
      : prev)),
  });

  const handleFormSaveDraft = async (data: Record<string, any>, versionId: string | null) => {
    if (!activeFormTemplateId) return;
    setSaving(true);
    try {
      await persistFormsData(activeFormTemplateId, data, false, versionId);
      setFormProgressMap(prev => ({
        ...prev,
        [activeFormTemplateId]: { ...prev[activeFormTemplateId], status: 'in_progress', data, versionId },
      }));
      toast.success('Draft saved');
    } catch (e: any) {
      toast.error(e?.message || 'Could not save your changes. Please try again.');
    } finally {
      setSaving(false);
    }
  };

  const handleFormSubmit = async (data: Record<string, any>, versionId: string | null) => {
    if (!activeFormTemplateId) return;
    setSaving(true);
    try {
      await persistFormsData(activeFormTemplateId, data, true, versionId);
      setFormProgressMap(prev => ({
        ...prev,
        [activeFormTemplateId]: { ...prev[activeFormTemplateId], status: 'completed', data, versionId },
      }));
      toast.success('Form completed!');
      setActiveFormTemplateId(null);
    } catch (e: any) {
      toast.error(e?.message || 'Could not save your changes. Please try again.');
    } finally {
      setSaving(false);
    }
  };

  const handleSubmitApplication = async () => {
    if (!applicationId || !allFormsCompleted) return;
    setSubmitting(true);
    try {
      const { data, error } = await supabase.functions.invoke('verify-and-submit', {
        body: { application_id: applicationId },
      });
      if (error) {
        const errMsg = typeof error === 'object' && error.message ? error.message : String(error);
        toast.error(errMsg || 'Submission failed');
        return;
      }
      if (data?.error) {
        toast.error(data.error);
        return;
      }
      toast.success(data?.message || 'Application submitted successfully!');
      navigate(`/applications/${applicationId}?submitted=1`);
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

  // Filling a specific form
  if (activeFormTemplateId && activeTemplate) {
    return (
      <DashboardLayout>
        <div className="max-w-4xl mx-auto space-y-6">
          <div className="flex items-center gap-4">
            <Button variant="ghost" size="icon" onClick={() => setActiveFormTemplateId(null)}>
              <ArrowLeft className="h-5 w-5" />
            </Button>
            <div>
              <h1 className="text-xl font-bold text-foreground">{activeTemplate.name}</h1>
              <p className="text-muted-foreground text-sm">Complete this form and submit</p>
            </div>
          </div>
          <ActiveFormFiller
            templateId={activeTemplate.id}
            initialData={formProgressMap[activeTemplate.id]?.data || {}}
            saving={saving}
            onSaveDraft={handleFormSaveDraft}
            onSubmit={handleFormSubmit}
            onChange={answerAutosave.typed}
            applicationId={applicationId}
            versionLocked={formProgressMap[activeTemplate.id]?.status === 'completed'}
            stepStorageKey={`applicationFormStep:${applicationId || 'unknown'}:${activeTemplate.id}`}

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

        {/* Progress Summary */}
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
                emptyText="No documents uploaded yet. Documents you attach inside form fields will appear here."
              />
            </CardContent>
          </Card>
        )}

        {matchedTemplates.length === 0 ? (
          <div className="text-center py-12 text-muted-foreground">
            No forms have been configured for this application type yet.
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
                        {tmpl.category && <Badge variant="outline" className="text-[10px] px-1.5 py-0">{tmpl.category}</Badge>}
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

            {/* Review button - always available in edit mode whenever any form has data */}
            {!showReview && completedCount > 0 && !allFormsCompleted && (
              <div className="flex justify-end pt-4 border-t">
                <Button size="lg" variant="outline" onClick={() => setShowReview(true)}>
                  <CheckCircle2 className="h-4 w-4 mr-2" /> Review Entered Data
                </Button>
              </div>
            )}

            {/* Submit / Review buttons - visible when all forms are completed */}
            {allFormsCompleted && !showReview && (
              <div className="flex justify-end pt-4 border-t gap-2">
                <Button data-rbac="application_management.edit"
                  size="lg"
                  variant="outline"
                  onClick={() => setShowReview(true)}
                  disabled={submitting}
                >
                  <CheckCircle2 className="h-4 w-4 mr-2" /> Review & Submit
                </Button>
                {reviewSettings?.application_review_enabled === false && (
                  <Button size="lg" onClick={handleSubmitApplication} disabled={submitting}>
                    {submitting ? (
                      <><Loader2 className="h-4 w-4 mr-2 animate-spin" /> Submitting...</>
                    ) : (
                      <><Send className="h-4 w-4 mr-2" /> Submit Application</>
                    )}
                  </Button>
                )}
              </div>
            )}

            {(allFormsCompleted || completedCount > 0) && showReview && (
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
                  mode={reviewSettings?.review_mode || 'readonly'}
                  loading={submitting}
                  onAcknowledge={handleSubmitApplication}
                  onEdit={(idx) => {
                    const tmpl = matchedTemplates[idx];
                    if (tmpl) {
                      setShowReview(false);
                      setActiveFormTemplateId(tmpl.id);
                    }
                  }}
                  title="Review Your Application"
                  description="Please review all entered information before final submission."
                />
                <div className="flex justify-start">
                  <Button variant="outline" onClick={() => setShowReview(false)}>
                    <ArrowLeft className="h-4 w-4 mr-2" /> Back to Forms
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
