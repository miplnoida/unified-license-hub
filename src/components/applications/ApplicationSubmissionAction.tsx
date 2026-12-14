import { Ban, Send } from 'lucide-react';
import { Button } from '@/components/ui/button';

interface Props {
  processing: boolean;
  taxonomyComplete: boolean;
  noTemplates: boolean;
  licenseBlocked: boolean;
  needsForms: boolean;
  canSubmit: boolean;
  paymentTabActive: boolean;
  formCount: number;
  filledCount: number;
  canCancel: boolean;
  onContinue: () => void;
  onCancel: () => void;
}

/** Plain-language next step for an applicant completing their application. */
export function ApplicationSubmissionAction({
  processing,
  taxonomyComplete,
  noTemplates,
  licenseBlocked,
  needsForms,
  canSubmit,
  paymentTabActive,
  formCount,
  filledCount,
  canCancel,
  onContinue,
  onCancel,
}: Props) {
  return (
    <div className="flex flex-col gap-4 rounded-lg border bg-muted/20 p-4 sm:flex-row sm:items-center sm:justify-between">
      <div className="space-y-1">
        <p className="text-sm font-semibold">
          {needsForms ? 'Next: finish your forms' : canSubmit ? 'Next: review and submit' : 'Before you can submit'}
        </p>
        <p id="application-submit-help" className="max-w-2xl text-sm text-muted-foreground">
          {!taxonomyComplete
            ? 'Select the sector, sub-sector and category in Details.'
            : licenseBlocked
              ? 'Your licence must be active before this application can be submitted.'
              : noTemplates
                ? 'No forms are configured for this selection. Please contact the regulator.'
                : needsForms
                  ? `Complete all ${formCount} required forms. You have completed ${filledCount}.`
                  : !canSubmit
                    ? paymentTabActive
                      ? 'Pay the full fee above before reviewing and submitting.'
                      : 'Open Payment and pay the full fee before reviewing and submitting.'
                    : 'Check your answers, accept the declaration, and then send the application for review.'}
        </p>
      </div>
      <div className="flex shrink-0 flex-col gap-2 sm:flex-row sm:items-center">
        <Button
          data-rbac="application_management.create"
          onClick={onContinue}
          disabled={processing || !taxonomyComplete || noTemplates || licenseBlocked || (!needsForms && !canSubmit)}
          className="w-full sm:w-auto"
          aria-describedby="application-submit-help"
        >
          <Send className="mr-2 h-4 w-4" />
          {processing
            ? 'Submitting...'
            : needsForms
              ? `Complete forms (${filledCount}/${formCount})`
              : 'Review & Submit'}
        </Button>

        {canCancel && (
          <Button
            variant="destructive"
            onClick={onCancel}
            disabled={processing}
            className="w-full sm:w-auto"
          >
            <Ban className="mr-2 h-4 w-4" />Cancel
          </Button>
        )}
      </div>
    </div>
  );
}
