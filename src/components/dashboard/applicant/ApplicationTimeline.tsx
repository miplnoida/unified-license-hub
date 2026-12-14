import { Card, CardContent } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Check, Circle, Clock } from 'lucide-react';
import { cn } from '@/lib/utils';
import { APPLICANT_TIMELINE_STEPS, applicantApplicationStage } from '@/lib/applicantApplicationStage';

interface Props {
  status: string | null | undefined;
  submittedAt?: string | null;
  applicationNumber?: string | null;
  /** Server answer: payment recorded for this application. */
  paymentLocked?: boolean | null;
}

export function ApplicationTimeline({ status, submittedAt, applicationNumber, paymentLocked }: Props) {
  const stage = applicantApplicationStage({ status, submitted_at: submittedAt }, paymentLocked);
  const idx = stage.step;

  return (
    <Card>
      <CardContent className="pt-5">
        <div className="flex items-center justify-between mb-4">
          <h3 className="text-sm font-semibold">Application timeline</h3>
          {applicationNumber && (
            <Badge variant="outline" className="font-mono text-[10px]">{applicationNumber}</Badge>
          )}
        </div>
        <ol className="relative border-l border-border ml-3 space-y-3">
          {APPLICANT_TIMELINE_STEPS.map((step, i) => {
            const done = i < idx;
            const current = i === idx;
            const label = step.key === 'decision' && stage.outcome ? stage.label : step.label;
            return (
              <li key={step.key} className="ml-4">
                <span
                  className={cn(
                    'absolute -left-[9px] flex h-4 w-4 items-center justify-center rounded-full border bg-background',
                    done && 'bg-primary border-primary text-primary-foreground',
                    current && 'border-primary text-primary',
                    !done && !current && 'border-muted-foreground/30 text-muted-foreground'
                  )}
                >
                  {done ? <Check className="h-3 w-3" /> : current ? <Clock className="h-3 w-3" /> : <Circle className="h-2 w-2" />}
                </span>
                <p
                  className={cn(
                    'text-sm',
                    current && 'font-semibold text-foreground',
                    done && 'text-foreground',
                    !done && !current && 'text-muted-foreground'
                  )}
                >
                  {label}
                </p>
                {current && stage.hint && <p className="text-xs text-muted-foreground mt-0.5">{stage.hint}</p>}
              </li>
            );
          })}
        </ol>
      </CardContent>
    </Card>
  );
}
