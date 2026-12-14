import { uploadAccept, uploadFileError, uploadFormatHint } from '@/lib/uploadRules';
/**
 * Email Preview & Edit dialog shown before a workflow action is executed.
 *
 * Loads all `approval_action_notifications` bindings for (step, action_type),
 * resolves each binding's notification_templates row, renders a realistic
 * subject/body preview with available variables, and lets the reviewer edit
 * subject/body per binding before confirming.
 *
 * On confirm: invokes onConfirm(overrides) where overrides is an array of
 * { binding_id, subject, body } for the bindings the reviewer changed (or
 * accepted). These flow through perform-workflow-action and ultimately to
 * dispatch-notification-event as subject_override / body_override.
 *
 * If there are no configured notifications, the dialog simply confirms the
 * action with a "no email is configured" notice — it does NOT block actions.
 */
import { useCallback, useEffect, useMemo, useRef, useState, type ChangeEvent } from 'react';
import { useQuery } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Textarea } from '@/components/ui/textarea';
import { Label } from '@/components/ui/label';
import { Badge } from '@/components/ui/badge';
import { Separator } from '@/components/ui/separator';
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription, DialogFooter } from '@/components/ui/dialog';
import { AlertTriangle, Loader2, Mail, RotateCcw, Send, PenLine, Eraser, Upload } from 'lucide-react';
import { getDefaultEventForAction, RECIPIENT_LABELS, type ActionNotificationRecipientType, type WorkflowEntityKind } from '@/hooks/useActionNotifications';
import type { WorkflowActionType } from '@/hooks/useWorkflowEngine';


export interface ActionNotificationOverride {
  binding_id: string;
  subject: string;
  body: string;
}

interface Props {
  open: boolean;
  onOpenChange: (v: boolean) => void;
  stepId: string;
  actionType: WorkflowActionType;
  actionLabel: string;
  comments: string;
  entityType: WorkflowEntityKind;
  entityId: string;
  /** Display name of the actor (for {{actor_name}} substitution). */
  actorName?: string | null;
  processing: boolean;
  /** When true, capture a digital signature before allowing confirm. */
  requireSignature?: boolean;
  onConfirm: (overrides: ActionNotificationOverride[], signatureDataUrl?: string | null) => void | Promise<void>;
}


interface BindingRow {
  id: string;
  step_id: string;
  action_type: string;
  event_key: string;
  recipient_type: ActionNotificationRecipientType;
  recipient_config: Record<string, any> | null;
  template_id: string | null;
  is_enabled: boolean;
  template?: { id: string; name: string; subject: string | null; body: string; channel: string; is_active: boolean } | null;
  template_found?: boolean;
  template_active?: boolean;
  template_id_was_null?: boolean;
}

interface BindingDiagnostic {
  currentStepId: string;
  actionType: WorkflowActionType;
  entityType: WorkflowEntityKind;
  expectedEventKey: string;
  foundApprovalActionNotificationsCount: number;
  templateIdIsNull: boolean;
  templateExistsAndActive: boolean;
}

const SIGNATURE_INK_COLOR = '#0f172a';
const SIGNATURE_BACKGROUND_COLOR = '#ffffff';
const SIGNATURE_MAX_FILE_BYTES = 2 * 1024 * 1024; // 2 MB
const SIGNATURE_MAX_WIDTH = 1200;
const SIGNATURE_MAX_HEIGHT = 400;
const SIGNATURE_RECOMMENDED = '600 × 200 px';
const SIGNATURE_HELP_TEXT = `Recommended ${SIGNATURE_RECOMMENDED} (max ${SIGNATURE_MAX_WIDTH} × ${SIGNATURE_MAX_HEIGHT} px), under 2 MB. ${uploadFormatHint('image')}.`;
const SIGNATURE_ALLOWED_TYPES = new Set(['image/png', 'image/jpeg', 'image/webp']);

/** Minimal `{{token}}` substitution mirroring the dispatch render function. */
function render(template: string | null | undefined, vars: Record<string, any>): string {
  if (!template) return '';
  return template.replace(/\{\{\s*([\w.]+)\s*\}\}/g, (_m, key: string) => {
    const path = key.split('.');
    let cur: any = vars;
    for (const p of path) {
      if (cur && typeof cur === 'object' && p in cur) cur = cur[p];
      else return `{{${key}}}`;
    }
    return cur == null ? '' : String(cur);
  });
}

function useBindings(stepId: string, actionType: WorkflowActionType, entityType: WorkflowEntityKind) {
  return useQuery({
    queryKey: ['preview_action_bindings', stepId, actionType, entityType],
    enabled: !!stepId,
    queryFn: async (): Promise<{ bindings: BindingRow[]; diagnostic: BindingDiagnostic; synthesized: boolean }> => {
      const expectedEventKey = getDefaultEventForAction(actionType, entityType);
      const { data, error } = await supabase
        .from('approval_action_notifications' as any)
        .select('id, step_id, action_type, event_key, recipient_type, recipient_config, template_id, is_enabled')
        .eq('step_id', stepId)
        .eq('action_type', actionType)
        .eq('is_enabled', true);
      if (error) throw error;
      const rows = (data ?? []) as unknown as BindingRow[];
      const templateIds = Array.from(new Set(rows.map(r => r.template_id).filter((x): x is string => !!x)));
      // Always look up an active email template for the expected event_key
      // (plus the alternate entity-prefix variant) so we can resolve bindings
      // whose template is missing/inactive, or synthesize a default binding
      // when nothing is configured at all.
      const altEventKey = expectedEventKey.startsWith('application.')
        ? expectedEventKey.replace('application.', 'registration.')
        : expectedEventKey.startsWith('registration.')
          ? expectedEventKey.replace('registration.', 'application.')
          : expectedEventKey;
      const eventKeys = Array.from(new Set([
        ...rows.map(r => r.event_key).filter(Boolean),
        expectedEventKey,
        altEventKey,
      ]));
      const tplMap = new Map<string, any>();
      const eventTplMap = new Map<string, any>();
      const [byId, byEvent] = await Promise.all([
        templateIds.length
          ? supabase
              .from('notification_templates')
              .select('id, name, subject, body, channel, is_active, event_type')
              .in('id', templateIds)
          : Promise.resolve({ data: [] as any[] }),
        eventKeys.length
          ? supabase
              .from('notification_templates')
              .select('id, name, subject, body, channel, is_active, event_type')
              .in('event_type', eventKeys)
              .eq('channel', 'email')
              .eq('is_active', true)
          : Promise.resolve({ data: [] as any[] }),
      ]);
      const tpls = [...(byId.data || []), ...(byEvent.data || [])];
      tpls.forEach((t: any) => {
        tplMap.set(t.id, t);
        if (t.channel === 'email' && t.is_active && !eventTplMap.has(t.event_type)) eventTplMap.set(t.event_type, t);
      });

      let synthesized = false;
      let resolvedRows: BindingRow[];
      if (rows.length === 0) {
        // No admin-configured binding for this (step, action). Synthesize a
        // virtual one against the best-matching active email template so the
        // reviewer can preview & send instead of seeing a misleading warning.
        // Runtime dispatch in perform-workflow-action already fires the
        // generic event for this action, so the email is sent either way.
        const tpl = eventTplMap.get(expectedEventKey) ?? eventTplMap.get(altEventKey) ?? null;
        if (tpl) {
          synthesized = true;
          resolvedRows = [{
            id: `synthetic:${stepId}:${actionType}`,
            step_id: stepId,
            action_type: actionType,
            event_key: tpl.event_type,
            recipient_type: 'applicant',
            recipient_config: {},
            template_id: tpl.id,
            is_enabled: true,
            template: tpl,
            template_found: true,
            template_active: true,
            template_id_was_null: false,
          }];
        } else {
          resolvedRows = [];
        }
      } else {
        resolvedRows = rows.map(r => {
          const direct = r.template_id ? (tplMap.get(r.template_id) ?? null) : null;
          const directOk = direct && direct.channel === 'email' && direct.is_active;
          const fallback = eventTplMap.get(r.event_key) ?? eventTplMap.get(expectedEventKey) ?? null;
          const template = directOk ? direct : (fallback ?? direct ?? null);
          return {
            ...r,
            template,
            template_found: !!template,
            template_active: !!template?.is_active,
            template_id_was_null: !r.template_id,
          };
        });
      }
      return {
        bindings: resolvedRows,
        synthesized,
        diagnostic: {
          currentStepId: stepId,
          actionType,
          entityType,
          expectedEventKey,
          foundApprovalActionNotificationsCount: rows.length,
          templateIdIsNull: rows.some(r => !r.template_id),
          templateExistsAndActive: resolvedRows.some(r => r.template?.channel === 'email' && r.template?.is_active),
        },
      };
    },
    staleTime: 30_000,
  });
}

function useEntityPreviewData(entityType: WorkflowEntityKind, entityId: string) {
  return useQuery({
    queryKey: ['preview_entity_vars', entityType, entityId],
    enabled: !!entityId,
    queryFn: async (): Promise<Record<string, any>> => {
      if (entityType === 'registration') {
        const { data } = await supabase
          .from('registrations')
          .select('id, email, status, registration_number, registration_reference, applicant_name')
          .eq('id', entityId)
          .maybeSingle();
        return {
          registration_id: entityId,
          registration_number: (data as any)?.registration_number || (data as any)?.registration_reference || '',
          applicant_email: (data as any)?.email || '',
          applicant_name: (data as any)?.applicant_name || '',
          status: (data as any)?.status || '',
        };
      }
      if (entityType === 'return') {
        const { data } = await supabase
          // EPR-01 — canonical Returns truth.
          .from('v_return_filing_workflow_state')
          .select('filing_id, filing_reference, status, status_label, period_label, period_end, entity_name')
          .eq('filing_id', entityId)
          .maybeSingle();
        return {
          return_id: entityId,
          return_name: (data as any)?.filing_reference || entityId,
          entity_name: (data as any)?.entity_name || 'Entity',
          period: (data as any)?.period_label || '',
          year: (data as any)?.period_end ? String((data as any).period_end).slice(0, 4) : '',
          status: (data as any)?.status_label || (data as any)?.status || '',
        };
      }
      const { data } = await supabase
        .from('applications')
        .select('id, status, application_number, applicant_id')
        .eq('id', entityId)
        .maybeSingle();
      return {
        application_id: entityId,
        application_number: (data as any)?.application_number || '',
        status: (data as any)?.status || '',
      };
    },
    staleTime: 30_000,
  });
}

function useStepPreviewData(stepId: string) {
  return useQuery({
    queryKey: ['preview_step_vars', stepId],
    enabled: !!stepId,
    queryFn: async (): Promise<Record<string, any>> => {
      const { data: step } = await supabase
        .from('approval_steps')
        .select('id, name, step_order, workflow_id')
        .eq('id', stepId)
        .maybeSingle();
      let workflow_name = '';
      if ((step as any)?.workflow_id) {
        const { data: wf } = await supabase
          .from('approval_workflows')
          .select('name')
          .eq('id', (step as any).workflow_id)
          .maybeSingle();
        workflow_name = (wf as any)?.name || '';
      }
      return {
        step_name: (step as any)?.name || '',
        step_order: (step as any)?.step_order ?? '',
        step_level: (step as any)?.step_order ?? '',
        workflow_name,
      };
    },
    staleTime: 30_000,
  });
}

export function WorkflowActionPreviewDialog({
  open, onOpenChange, stepId, actionType, actionLabel, comments,
  entityType, entityId, actorName, processing, requireSignature, onConfirm,
}: Props) {
  const expectedEventKey = getDefaultEventForAction(actionType, entityType);

  const { data: bindingResult, isLoading } = useBindings(stepId, actionType, entityType);
  const bindings = bindingResult?.bindings ?? [];
  const synthesized = bindingResult?.synthesized ?? false;
  const diagnostic = bindingResult?.diagnostic ?? {
    currentStepId: stepId,
    actionType,
    entityType,
    expectedEventKey,
    foundApprovalActionNotificationsCount: 0,
    templateIdIsNull: false,
    templateExistsAndActive: false,
  };
  const { data: entityVars = {} } = useEntityPreviewData(entityType, entityId);
  const { data: stepVars = {} } = useStepPreviewData(stepId);

  const vars = useMemo(() => ({
    ...entityVars,
    ...stepVars,
    action_type: actionType,
    action_label: actionLabel,
    comments: comments || '',
    remarks: comments || '',
    actor_name: actorName || 'Reviewer',
    reviewer_name: actorName || 'Reviewer',
    app_name: 'Unified License Hub',
  }), [entityVars, stepVars, actionType, actionLabel, comments, actorName]);

  // Per-binding editable subject/body. Reset whenever the dialog opens or
  // bindings change so reviewers always see the freshly rendered template.
  const [edited, setEdited] = useState<Record<string, { subject: string; body: string }>>({});
  useEffect(() => {
    if (!open) return;
    const next: Record<string, { subject: string; body: string }> = {};
    for (const b of bindings) {
      next[b.id] = {
        subject: render(b.template?.subject || `[${actionLabel}] {{application_number}}{{registration_number}}`, vars),
        body: render(b.template?.body || `Hello,\n\nThe reviewer has performed action: ${actionLabel}.\n\nRemarks:\n{{comments}}\n\nThank you.`, vars),
      };
    }
    setEdited(next);
  // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open, bindings.map(b => b.id).join(','), actionLabel]);

  const resetBinding = (b: BindingRow) => {
    setEdited(prev => ({
      ...prev,
      [b.id]: {
        subject: render(b.template?.subject || `[${actionLabel}] {{application_number}}{{registration_number}}`, vars),
        body: render(b.template?.body || `Hello,\n\nThe reviewer has performed action: ${actionLabel}.\n\nRemarks:\n{{comments}}\n\nThank you.`, vars),
      },
    }));
  };

  const recipientSummary = (b: BindingRow): string => {
    const label = RECIPIENT_LABELS[b.recipient_type] || b.recipient_type;
    if (b.recipient_type === 'custom_email') {
      const email = b.recipient_config?.email || '(no email set)';
      return `${label}: ${email}`;
    }
    if (b.recipient_type === 'role') {
      const role = b.recipient_config?.role || b.recipient_config?.role_name || '(no role set)';
      return `${label}: ${role}`;
    }
    return label;
  };

  // ─── Digital signature capture (only when requireSignature) ───
  const sigCanvasRef = useRef<HTMLCanvasElement | null>(null);
  const sigFileInputRef = useRef<HTMLInputElement | null>(null);
  const sigCanvasInitializedRef = useRef(false);
  const sigPresentRef = useRef(false);
  const [sigCanvasNode, setSigCanvasNode] = useState<HTMLCanvasElement | null>(null);
  const [signatureDataUrl, setSignatureDataUrl] = useState<string | null>(null);
  const [sigHasInk, setSigHasInk] = useState(false);
  const [uploadedSignatureName, setUploadedSignatureName] = useState<string | null>(null);
  const [signatureUploadError, setSignatureUploadError] = useState<string | null>(null);

  const setSignatureCanvasRef = useCallback((node: HTMLCanvasElement | null) => {
    sigCanvasRef.current = node;
    setSigCanvasNode(node);
  }, []);

  const getCanvasCssSize = useCallback((canvas: HTMLCanvasElement) => {
    const rect = canvas.getBoundingClientRect();
    const width = Math.round(rect.width || canvas.clientWidth || canvas.offsetWidth);
    const height = Math.round(rect.height || canvas.clientHeight || canvas.offsetHeight);
    if (!width || !height) return null;
    return { width, height };
  }, []);

  const applyCanvasDefaults = useCallback((ctx: CanvasRenderingContext2D) => {
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    ctx.lineWidth = 2.25;
    ctx.strokeStyle = SIGNATURE_INK_COLOR;
    ctx.fillStyle = SIGNATURE_INK_COLOR;
  }, []);

  const initSignatureCanvas = useCallback((force = false) => {
    const canvas = sigCanvasRef.current;
    if (!canvas) return false;
    const size = getCanvasCssSize(canvas);
    if (!size) return false;
    const dpr = window.devicePixelRatio || 1;
    const targetWidth = Math.max(1, Math.round(size.width * dpr));
    const targetHeight = Math.max(1, Math.round(size.height * dpr));
    const ctx = canvas.getContext('2d');
    if (!ctx) return false;

    if (!force && sigCanvasInitializedRef.current) {
      // Once a signature exists, do not let ResizeObserver rescale/repaint the
      // canvas: assigning width/height clears bitmap contents immediately.
      if (sigPresentRef.current) {
        applyCanvasDefaults(ctx);
        return true;
      }
      if (canvas.width === targetWidth && canvas.height === targetHeight) {
        applyCanvasDefaults(ctx);
        return true;
      }
    }

    canvas.width = targetWidth;
    canvas.height = targetHeight;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.fillStyle = SIGNATURE_BACKGROUND_COLOR;
    ctx.fillRect(0, 0, size.width, size.height);
    applyCanvasDefaults(ctx);
    sigCanvasInitializedRef.current = true;
    return true;
  }, [applyCanvasDefaults, getCanvasCssSize]);

  const commitCanvasSignature = useCallback(() => {
    const canvas = sigCanvasRef.current;
    if (!canvas) return;
    try {
      const dataUrl = canvas.toDataURL('image/png');
      sigPresentRef.current = true;
      setSigHasInk(true);
      setSignatureDataUrl(dataUrl);
    } catch {
      // Ignore read failures; the user can clear and try again.
    }
  }, []);

  useEffect(() => {
    if (!open) {
      setSignatureDataUrl(null);
      setSigHasInk(false);
      setUploadedSignatureName(null);
      setSignatureUploadError(null);
      sigPresentRef.current = false;
      sigCanvasInitializedRef.current = false;
      if (sigFileInputRef.current) sigFileInputRef.current.value = '';
    }
  }, [open]);

  useEffect(() => {
    if (!open || !requireSignature) return;
    const canvas = sigCanvasNode;
    if (!canvas) return;
    let drawing = false;
    let lastX = 0, lastY = 0;
    let raf = 0;

    const posFromEvent = (e: PointerEvent) => {
      const rect = canvas.getBoundingClientRect();
      return { x: e.clientX - rect.left, y: e.clientY - rect.top };
    };
    const onDown = (e: PointerEvent) => {
      if (!initSignatureCanvas()) return;
      const ctx = canvas.getContext('2d');
      if (!ctx) return;
      applyCanvasDefaults(ctx);
      drawing = true;
      const { x, y } = posFromEvent(e);
      lastX = x; lastY = y;
      setUploadedSignatureName(null);
      setSignatureUploadError(null);
      if (sigFileInputRef.current) sigFileInputRef.current.value = '';
      ctx.beginPath();
      ctx.fillStyle = SIGNATURE_INK_COLOR;
      ctx.arc(x, y, 1.6, 0, Math.PI * 2);
      ctx.fill();
      ctx.strokeStyle = SIGNATURE_INK_COLOR;
      commitCanvasSignature();
      try { canvas.setPointerCapture(e.pointerId); } catch { /* ignore */ }
      e.preventDefault();
    };
    const onMove = (e: PointerEvent) => {
      if (!drawing) return;
      const ctx = canvas.getContext('2d');
      if (!ctx) return;
      const { x, y } = posFromEvent(e);
      ctx.beginPath();
      ctx.moveTo(lastX, lastY);
      ctx.lineTo(x, y);
      ctx.stroke();
      lastX = x; lastY = y;
      sigPresentRef.current = true;
      setSigHasInk(true);
      e.preventDefault();
    };
    const onUp = (e: PointerEvent) => {
      if (!drawing) return;
      drawing = false;
      try { canvas.releasePointerCapture(e.pointerId); } catch { /* ignore */ }
      commitCanvasSignature();
    };

    const tryInit = () => {
      if (!sigPresentRef.current && !initSignatureCanvas()) {
        raf = window.requestAnimationFrame(tryInit);
      }
    };

    canvas.addEventListener('pointerdown', onDown);
    canvas.addEventListener('pointermove', onMove);
    canvas.addEventListener('pointerup', onUp);
    canvas.addEventListener('pointerleave', onUp);
    canvas.addEventListener('pointercancel', onUp);

    // Try immediate init; if dialog layout is not ready yet, retry on the next
    // animation frame and via ResizeObserver. Never repaint after signature.
    tryInit();
    const initCanvas = () => {
      if (!sigPresentRef.current) initSignatureCanvas();
    };
    const ro = new ResizeObserver(() => { initCanvas(); });
    ro.observe(canvas);

    return () => {
      window.cancelAnimationFrame(raf);
      ro.disconnect();
      canvas.removeEventListener('pointerdown', onDown);
      canvas.removeEventListener('pointermove', onMove);
      canvas.removeEventListener('pointerup', onUp);
      canvas.removeEventListener('pointerleave', onUp);
      canvas.removeEventListener('pointercancel', onUp);
    };
  }, [applyCanvasDefaults, commitCanvasSignature, initSignatureCanvas, open, requireSignature, sigCanvasNode]);


  const handleSignatureUpload = async (event: ChangeEvent<HTMLInputElement>) => {
    const input = event.target;
    const file = input.files?.[0];
    if (!file) return;

    const resetInput = () => { input.value = ''; };
    const fail = (message: string) => {
      setSignatureUploadError(message);
      setSignatureDataUrl(null);
      setSigHasInk(false);
      setUploadedSignatureName(null);
      sigPresentRef.current = false;
      resetInput();
    };

    const formatError = await uploadFileError(file, 'image');
    if (formatError) {
      // The signature already provided is kept; only the refused choice is cleared.
      setSignatureUploadError(formatError);
      resetInput();
      return;
    }
    if (file.size > SIGNATURE_MAX_FILE_BYTES) {
      const actualMb = (file.size / (1024 * 1024)).toFixed(2);
      fail(`This image is ${actualMb} MB. Please upload a signature under 2 MB (recommended ${SIGNATURE_RECOMMENDED}).`);
      return;
    }

    const reader = new FileReader();
    reader.onload = () => {
      if (typeof reader.result !== 'string') {
        fail('Unable to read the signature image. Please try a different file.');
        return;
      }
      const sourceDataUrl = reader.result;

      const img = new Image();
      img.onload = () => {
        if (img.width > SIGNATURE_MAX_WIDTH || img.height > SIGNATURE_MAX_HEIGHT) {
          fail(`This image is ${img.width} × ${img.height} px. Please upload a signature no larger than ${SIGNATURE_MAX_WIDTH} × ${SIGNATURE_MAX_HEIGHT} px (recommended ${SIGNATURE_RECOMMENDED}).`);
          return;
        }

        const canvas = sigCanvasRef.current;
        if (!canvas || !initSignatureCanvas(true)) {
          fail('Unable to prepare the signature canvas. Please try again.');
          return;
        }
        const ctx = canvas.getContext('2d');
        const size = getCanvasCssSize(canvas);
        if (!ctx || !size) {
          fail('Unable to prepare the signature canvas. Please try again.');
          return;
        }

        ctx.fillStyle = SIGNATURE_BACKGROUND_COLOR;
        ctx.fillRect(0, 0, size.width, size.height);
        const padding = 12;
        const maxWidth = Math.max(1, size.width - padding * 2);
        const maxHeight = Math.max(1, size.height - padding * 2);
        const scale = Math.min(maxWidth / img.width, maxHeight / img.height, 1);
        const drawWidth = img.width * scale;
        const drawHeight = img.height * scale;
        const dx = (size.width - drawWidth) / 2;
        const dy = (size.height - drawHeight) / 2;
        ctx.drawImage(img, dx, dy, drawWidth, drawHeight);
        applyCanvasDefaults(ctx);

        let normalized: string;
        try {
          normalized = canvas.toDataURL('image/png');
        } catch {
          fail('Unable to process this signature image. Please try a different file.');
          return;
        }

        setSignatureUploadError(null);
        sigPresentRef.current = true;
        setSignatureDataUrl(normalized);
        setSigHasInk(true);
        setUploadedSignatureName(file.name);
      };
      img.onerror = () => fail('This file could not be read as an image. Please upload a valid PNG, JPG, JPEG, or WebP.');
      img.src = sourceDataUrl;
    };
    reader.onerror = () => fail('Unable to read the signature image. Please try a different file.');
    reader.readAsDataURL(file);
  };



  const clearSignature = () => {
    sigPresentRef.current = false;
    initSignatureCanvas(true);
    if (sigFileInputRef.current) sigFileInputRef.current.value = '';
    setUploadedSignatureName(null);
    setSignatureUploadError(null);
    setSigHasInk(false);
    setSignatureDataUrl(null);
  };

  const signatureMissing = !!requireSignature && !signatureDataUrl;

  const handleConfirm = async () => {
    if (signatureMissing) return;
    const overrides: ActionNotificationOverride[] = bindings.map(b => ({
      binding_id: b.id,
      subject: edited[b.id]?.subject ?? '',
      body: edited[b.id]?.body ?? '',
    }));
    await onConfirm(overrides, requireSignature ? signatureDataUrl : null);
  };


  return (
    <Dialog open={open} onOpenChange={(v) => { if (!processing) onOpenChange(v); }}>
      <DialogContent
        className="max-w-2xl max-h-[85vh] overflow-y-auto"
        onPointerDownOutside={(event) => { if (requireSignature) event.preventDefault(); }}
        onFocusOutside={(event) => { if (requireSignature) event.preventDefault(); }}
        onInteractOutside={(event) => { if (requireSignature) event.preventDefault(); }}
        onEscapeKeyDown={(event) => { if (processing) event.preventDefault(); }}
      >
        <DialogHeader>
          <DialogTitle className="flex items-center gap-2">
            <Mail className="h-5 w-5 text-primary" /> Preview &amp; Send — {actionLabel}
          </DialogTitle>
          <DialogDescription>
            Review the notification email(s) below. You can edit the subject and body before sending.
            Action will not be executed until you click <strong>Confirm &amp; Send</strong>.
          </DialogDescription>
        </DialogHeader>

        <div className="space-y-4">
          <div className="rounded-md bg-muted/40 border p-3 text-xs space-y-1">
            <div><span className="text-muted-foreground">Action:</span> <strong>{actionLabel}</strong></div>
            {comments && (
              <div className="whitespace-pre-wrap"><span className="text-muted-foreground">Remarks:</span> {comments}</div>
            )}
          </div>

          {isLoading ? (
            <div className="flex items-center gap-2 text-sm text-muted-foreground py-6 justify-center">
              <Loader2 className="h-4 w-4 animate-spin" /> Loading notification templates…
            </div>
          ) : bindings.length === 0 ? (
            <div className="flex items-start gap-2 rounded-md border bg-muted/40 p-3 text-sm">
              <AlertTriangle className="h-4 w-4 text-muted-foreground mt-0.5 shrink-0" />
              <div className="space-y-1">
                <p className="font-medium">No email will be sent for this action.</p>
                <p className="text-xs text-muted-foreground">
                  No active email template was found for <code>{diagnostic.expectedEventKey}</code>.
                  You can still proceed — the action will be recorded without an outbound email.
                </p>
              </div>
            </div>
          ) : (
            <>
            {synthesized && (
              <p className="text-xs text-muted-foreground">
                Using the default email template for <code>{diagnostic.expectedEventKey}</code> (no custom binding configured for this step/action).
              </p>
            )}
            {bindings.map((b, idx) => {
              const e = edited[b.id] || { subject: '', body: '' };
              const noTemplate = !b.template;
              const recipientWarning =
                (b.recipient_type === 'custom_email' && !b.recipient_config?.email) ||
                (b.recipient_type === 'role' && !(b.recipient_config?.role || b.recipient_config?.role_name));
              return (
                <div key={b.id} className="rounded-md border p-3 space-y-3">
                  <div className="flex items-center justify-between gap-2 flex-wrap">
                    <div className="flex items-center gap-2 text-xs flex-wrap">
                      <Badge variant="outline">Email {idx + 1} of {bindings.length}</Badge>
                      <span className="text-muted-foreground">{recipientSummary(b)}</span>
                      {b.template && <span className="text-muted-foreground">· Template: <strong>{b.template.name}</strong></span>}
                    </div>
                    <Button data-rbac="application_management.edit" type="button" size="sm" variant="ghost" onClick={() => resetBinding(b)} disabled={processing}>
                      <RotateCcw className="h-3.5 w-3.5 mr-1" /> Reset to template
                    </Button>
                  </div>
                  {noTemplate && (
                    <p className="text-xs text-warning">No template bound — a basic default is used.</p>
                  )}
                  {recipientWarning && (
                    <p className="text-xs text-destructive">Recipient is not fully configured; this email may not be delivered.</p>
                  )}
                  <div className="space-y-1">
                    <Label className="text-xs">Subject</Label>
                    <Input
                      value={e.subject}
                      onChange={(ev) => setEdited(prev => ({ ...prev, [b.id]: { ...prev[b.id], subject: ev.target.value } }))}
                      disabled={processing}
                    />
                  </div>
                  <div className="space-y-1">
                    <Label className="text-xs">Body</Label>
                    <Textarea
                      value={e.body}
                      onChange={(ev) => setEdited(prev => ({ ...prev, [b.id]: { ...prev[b.id], body: ev.target.value } }))}
                      rows={8}
                      disabled={processing}
                    />
                  </div>
                </div>
              );
            })}
            </>
          )}

          {requireSignature && (
            <div className="rounded-md border border-primary/40 bg-primary/5 p-3 space-y-2">
              <div className="flex items-center justify-between gap-2">
                <div className="flex items-center gap-2 text-sm font-medium">
                  <PenLine className="h-4 w-4 text-primary" />
                  Digital signature required
                </div>
                <Button type="button" size="sm" variant="ghost" onClick={clearSignature} disabled={processing}>
                  <Eraser className="h-3.5 w-3.5 mr-1" /> Clear
                </Button>
              </div>
              <p className="text-xs text-muted-foreground">
                Sign inside the box below to confirm this action. Your signature will be stored with the audit record.
              </p>
              <canvas
                ref={setSignatureCanvasRef}
                className="w-full h-40 rounded border border-border bg-white touch-none cursor-crosshair"
                style={{ touchAction: 'none' }}
              />
              <div className="flex flex-col gap-2 rounded-md border border-dashed border-border bg-background p-3 sm:flex-row sm:items-center sm:justify-between">
                <div className="space-y-1">
                  <p className="text-xs font-medium">Upload digital signature</p>
                  <p className="text-xs text-muted-foreground">{SIGNATURE_HELP_TEXT}</p>
                </div>
                <input
                  ref={sigFileInputRef}
                  type="file"
                  accept={uploadAccept('image')}
                  className="hidden"
                  onChange={handleSignatureUpload}
                  disabled={processing}
                />
                <Button data-rbac="application_management.edit"
                  type="button"
                  size="sm"
                  variant="outline"
                  onClick={() => sigFileInputRef.current?.click()}
                  disabled={processing}
                >
                  <Upload className="h-3.5 w-3.5 mr-1" /> Upload
                </Button>
              </div>
              {signatureUploadError && (
                <div className="flex items-start gap-2 rounded-md border border-destructive/40 bg-destructive/5 p-2 text-xs text-destructive">
                  <AlertTriangle className="h-3.5 w-3.5 mt-0.5 shrink-0" />
                  <span>{signatureUploadError}</span>
                </div>
              )}
              {uploadedSignatureName && signatureDataUrl && (
                <div className="rounded-md border bg-background p-2 space-y-2">
                  <p className="text-xs font-medium text-success">
                    Signature uploaded. Review it below, then click Confirm &amp; Send.
                  </p>
                  <div className="flex items-center justify-between gap-2 text-xs">
                    <span className="font-medium">Uploaded signature</span>
                    <span className="truncate text-muted-foreground">{uploadedSignatureName}</span>
                  </div>
                  <img
                    src={signatureDataUrl}
                    alt="Uploaded digital signature preview"
                    className="max-h-24 w-full rounded border border-border object-contain"
                  />
                </div>
              )}
              {signatureMissing && (
                <p className="text-xs text-destructive">Please sign above before confirming.</p>
              )}
            </div>
          )}
        </div>

        <Separator />
        <DialogFooter className="gap-2">
          <Button variant="outline" onClick={() => onOpenChange(false)} disabled={processing}>
            Cancel
          </Button>
          <Button data-rbac="application_management.approve" onClick={handleConfirm} disabled={processing || signatureMissing}>
            {processing ? <Loader2 className="h-4 w-4 mr-2 animate-spin" /> : <Send className="h-4 w-4 mr-2" />}
            Confirm &amp; Send
          </Button>
        </DialogFooter>

      </DialogContent>
    </Dialog>
  );
}
