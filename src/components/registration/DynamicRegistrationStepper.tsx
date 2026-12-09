import { useEffect, useRef } from 'react';
import { cn } from '@/lib/utils';
import { Check } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { ScrollArea, ScrollBar } from '@/components/ui/scroll-area';

interface Props {
  steps: string[];
  currentStep: number;
  completedSteps: Set<number>;
  /** Furthest step index the user has reached; steps up to it are navigable. */
  maxVisitedStep?: number;
  onStepClick?: (idx: number) => void;
}

export function DynamicRegistrationStepper({ steps, currentStep, completedSteps, maxVisitedStep, onStepClick }: Props) {
  const furthestStep = Math.max(maxVisitedStep ?? 0, currentStep);
  const scrollRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const scroller = scrollRef.current?.querySelector<HTMLElement>('[data-radix-scroll-area-viewport]');
    const active = scroller?.querySelector<HTMLElement>('[aria-current="step"]');
    if (!scroller || !active) return;
    const left = active.getBoundingClientRect().left - scroller.getBoundingClientRect().left + scroller.scrollLeft;
    if (left < scroller.scrollLeft || left + active.offsetWidth > scroller.scrollLeft + scroller.clientWidth) {
      scroller.scrollLeft = Math.max(0, left - (scroller.clientWidth - active.offsetWidth) / 2);
    }
  }, [currentStep, steps.length]);

  return (
    <div className="w-full min-w-0" aria-label="Registration progress">
      {/* Desktop stepper */}
      <div className="hidden md:block">
        <div className="flex items-start justify-between gap-4 mb-2 px-1">
          <span className="shrink-0 text-sm font-medium text-foreground">
            Step {currentStep + 1} of {steps.length}
          </span>
          <span className="min-w-0 text-right text-sm text-muted-foreground break-words [overflow-wrap:anywhere]" title={steps[currentStep]}>
            {steps[currentStep]}
          </span>
        </div>
        <ScrollArea
          ref={scrollRef}
          type="always"
          role="region"
          aria-label="Registration steps"
          className="w-full rounded-lg border border-border bg-muted/20"
        >
          <div className="relative flex w-max min-w-full items-start py-3">
          {steps.map((label, idx) => {
            const isCompleted = completedSteps.has(idx);
            const isCurrent = idx === currentStep;
            const isClickable = !!onStepClick && idx <= furthestStep && !isCurrent;

            return (
              <div key={idx} className="relative w-56 shrink-0 flex flex-col items-center px-4" aria-current={isCurrent ? 'step' : undefined}>
                  {idx < steps.length - 1 && <span aria-hidden="true" className="absolute left-[calc(50%+3rem)] top-4 h-px w-32 bg-border" />}
                  <Button
                    type="button"
                    variant="ghost"
                    size="icon"
                    onClick={isClickable ? () => onStepClick?.(idx) : undefined}
                    disabled={!isClickable}
                    className={cn(
                      'flex h-9 w-9 shrink-0 p-0 items-center justify-center rounded-full border-2 transition-colors motion-reduce:transition-none text-sm font-semibold disabled:opacity-100',
                      isCurrent && 'border-primary bg-primary text-primary-foreground shadow-md ring-4 ring-primary/20',
                      isCompleted && !isCurrent && 'border-primary bg-primary/10 text-primary',
                      !isCurrent && !isCompleted && 'border-muted-foreground/30 text-muted-foreground bg-background',
                      isClickable && 'cursor-pointer hover:ring-2 hover:ring-primary/40',
                      !isClickable && 'cursor-default',
                    )}
                    aria-label={`Go to step ${idx + 1}: ${label}`}
                    title={label}
                  >
                    {isCompleted && !isCurrent ? <Check className="h-4 w-4" /> : idx + 1}
                  </Button>
                  <span
                    className={cn(
                      'mt-2 text-xs leading-5 font-medium transition-colors text-center w-full whitespace-normal break-words [overflow-wrap:anywhere]',
                      isCurrent && 'text-primary',
                      isCompleted && !isCurrent && 'text-primary/80',
                      !isCurrent && !isCompleted && 'text-muted-foreground',
                    )}
                    title={label}
                  >
                    {label}
                  </span>
              </div>
            );
          })}
          </div>
          <ScrollBar orientation="horizontal" className="[&>div]:bg-muted-foreground/60" />
        </ScrollArea>
      </div>

      {/* Mobile stepper */}
      <div className="md:hidden">
        <div className="flex flex-col gap-1 mb-3">
          <span className="text-sm font-medium text-foreground">
            Step {currentStep + 1} of {steps.length}
          </span>
          <span className="text-sm text-muted-foreground whitespace-normal break-words [overflow-wrap:anywhere]" title={steps[currentStep]}>
            {steps[currentStep]}
          </span>
        </div>
        <div className="flex gap-1">
          {steps.map((_, idx) => (
            <div
              key={idx}
              className={cn(
                'h-1.5 flex-1 rounded-full transition-colors duration-300',
                idx <= currentStep ? 'bg-primary' : 'bg-muted-foreground/20',
              )}
            />
          ))}
        </div>
      </div>
    </div>
  );
}
