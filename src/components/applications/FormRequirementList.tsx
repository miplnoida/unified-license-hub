import { Link } from 'react-router-dom';
import { AlertTriangle, CheckCircle2, ChevronDown, FileText, Info, Paperclip, Settings2 } from 'lucide-react';
import { Badge } from '@/components/ui/badge';
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from '@/components/ui/collapsible';
import { cn } from '@/lib/utils';
import {
  groupMissingItemsBySection,
  notEvaluatedReasonLabel,
  requirementFormLink,
  requirementPresentation,
  type FormRequirementDetail,
  type RequirementTone,
} from '@/lib/licensingReadiness';

interface Props {
  applicationId: string;
  requirements: FormRequirementDetail[];
  /** Templates the application's forms view can open; others get no link. */
  linkableTemplateIds?: string[];
  /** Whether "Open form" should be offered at all (applicants: only while editable). */
  allowFormLinks?: boolean;
  /** Label for the form link: staff review it, applicants complete it. */
  formLinkLabel?: string;
  /** Staff who may manage forms get a link to the form's configuration. */
  canManageForms?: boolean;
}

const TONE_BADGE: Record<RequirementTone, string> = {
  clear: 'border-success/40 text-success',
  neutral: 'border-border text-muted-foreground',
  incomplete: 'border-destructive/50 text-destructive',
  attention: 'border-warning/60 text-warning-foreground bg-warning/10',
};

function ToneIcon({ tone }: { tone: RequirementTone }) {
  if (tone === 'clear') return <CheckCircle2 className="h-4 w-4 shrink-0 text-success" />;
  if (tone === 'neutral') return <CheckCircle2 className="h-4 w-4 shrink-0 text-muted-foreground" />;
  if (tone === 'attention') return <Info className="h-4 w-4 shrink-0 text-warning" />;
  return <AlertTriangle className="h-4 w-4 shrink-0 text-destructive" />;
}

/**
 * Form-by-form status exactly as the server diagnosed it. Used on the regulator
 * prerequisite panel and on the applicant's screens so both read the same words.
 */
export function FormRequirementList({
  applicationId,
  requirements,
  linkableTemplateIds,
  allowFormLinks = true,
  formLinkLabel = 'Open form',
  canManageForms = false,
}: Props) {
  if (!requirements.length) return null;

  return (
    <ul className="space-y-2" data-testid="form-requirement-list">
      {requirements.map((req) => {
        const { label, tone } = requirementPresentation(req);
        const settled = tone === 'clear' || tone === 'neutral';
        const groups = groupMissingItemsBySection(req.missing_items);
        const skipped = Array.isArray(req.not_evaluated) ? req.not_evaluated : [];
        const canLink = allowFormLinks
          && req.diagnosis !== 'CONFIGURATION_MISSING'
          && (!linkableTemplateIds || linkableTemplateIds.includes(req.template_id));
        const firstSection = groups[0]?.sectionId ?? null;

        const header = (
          <div className="flex flex-wrap items-center gap-2 text-left">
            <ToneIcon tone={tone} />
            <FileText className="h-4 w-4 shrink-0 text-muted-foreground" />
            <span className="font-medium text-foreground">{req.form_name}</span>
            {req.form_version_label && (
              <span className="font-mono text-xs text-muted-foreground">{req.form_version_label}</span>
            )}
            <Badge variant="outline" className={cn('text-[11px]', TONE_BADGE[tone])}>{label}</Badge>
            {!req.is_required && <Badge variant="outline" className="text-[11px] text-muted-foreground">Optional</Badge>}
          </div>
        );

        if (settled && groups.length === 0) {
          return (
            <li key={req.requirement_id} className="rounded-md border border-border/60 bg-background px-3 py-2 text-sm">
              {header}
            </li>
          );
        }

        return (
          <li key={req.requirement_id} className="rounded-md border border-border/60 bg-background text-sm">
            <Collapsible defaultOpen={!settled}>
              <CollapsibleTrigger className="group flex w-full items-center justify-between gap-2 px-3 py-2">
                {header}
                <ChevronDown className="h-4 w-4 shrink-0 text-muted-foreground transition-transform group-data-[state=open]:rotate-180" />
              </CollapsibleTrigger>
              <CollapsibleContent className="space-y-3 border-t border-border/60 px-3 py-3 text-foreground">
                {req.reason && <p>{req.reason}</p>}

                {groups.length > 0 && (
                  <div className="space-y-2">
                    <p className="text-xs font-medium uppercase tracking-wide text-muted-foreground">
                      {settled ? 'Mandatory items left unanswered in the submitted form' : 'Missing mandatory items'}
                    </p>
                    {groups.map((group) => (
                      <div key={`${group.sectionId}-${group.sectionTitle}`}>
                        <div className="flex flex-wrap items-center gap-2">
                          <span className="font-medium">{group.sectionTitle}</span>
                          {canLink && (
                            <Link
                              to={requirementFormLink(applicationId, req.template_id, group.sectionId)}
                              className="text-xs text-primary underline underline-offset-2"
                            >
                              Go to section
                            </Link>
                          )}
                        </div>
                        <ul className="mt-1 space-y-0.5 pl-1">
                          {group.items.map((item) => (
                            <li key={`${item.field_id}-${item.field_name}`} className="flex items-center gap-2">
                              {item.kind === 'document'
                                ? <Paperclip className="h-3.5 w-3.5 shrink-0 text-muted-foreground" />
                                : <span className="h-1.5 w-1.5 shrink-0 rounded-full bg-muted-foreground" />}
                              <span>{item.label || item.field_name}</span>
                              {item.kind === 'document' && <span className="text-xs text-muted-foreground">document</span>}
                            </li>
                          ))}
                        </ul>
                      </div>
                    ))}
                  </div>
                )}

                {skipped.length > 0 && (
                  <p className="text-xs text-muted-foreground">
                    Not checked item by item:{' '}
                    {skipped.map((s) => `${s.section_title || 'Untitled section'} (${notEvaluatedReasonLabel(s.reason)})`).join('; ')}.
                  </p>
                )}

                {!settled && req.field_evaluation === 'NOT_EVALUATED' && req.response && (
                  <p className="text-xs text-muted-foreground">
                    Mandatory items could not be checked for this form, so none are listed.
                  </p>
                )}

                <div className="flex flex-wrap gap-3">
                  {canLink && (
                    <Link
                      to={requirementFormLink(applicationId, req.template_id, firstSection)}
                      className="inline-flex items-center gap-1 text-primary underline underline-offset-2"
                    >
                      <FileText className="h-3.5 w-3.5" /> {formLinkLabel}
                    </Link>
                  )}
                  {canManageForms && req.diagnosis === 'CONFIGURATION_MISSING' && req.template_id && (
                    <Link
                      to={`/admin/forms/${req.template_id}/view`}
                      className="inline-flex items-center gap-1 text-primary underline underline-offset-2"
                    >
                      <Settings2 className="h-3.5 w-3.5" /> Open form configuration
                    </Link>
                  )}
                </div>
              </CollapsibleContent>
            </Collapsible>
          </li>
        );
      })}
    </ul>
  );
}
