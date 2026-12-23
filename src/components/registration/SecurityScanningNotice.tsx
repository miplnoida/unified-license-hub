import { useState } from 'react';
import { ChevronDown, ShieldCheck } from 'lucide-react';
import { Card } from '@/components/ui/card';
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from '@/components/ui/collapsible';
import { cn } from '@/lib/utils';

interface SecurityScanningNoticeProps {
  className?: string;
  restrictionText: string;
}

/**
 * Applicant-friendly notice explaining how uploaded files are checked.
 * It describes the built-in content check only — it is not an antivirus engine
 * and must never be described as one. UI only.
 */
export function SecurityScanningNotice({ className, restrictionText }: SecurityScanningNoticeProps) {
  const [open, setOpen] = useState(false);

  return (
    <Card className={cn('border-border bg-card', className)}>
      <Collapsible open={open} onOpenChange={setOpen}>
        <CollapsibleTrigger className="flex w-full items-center gap-3 p-4 text-left">
          <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-primary/10 text-primary">
            <ShieldCheck className="h-5 w-5" />
          </div>
          <div className="min-w-0 flex-1">
            <div className="text-sm font-semibold text-foreground">Security &amp; file checks</div>
            <div className="text-xs text-muted-foreground">
              Every upload is checked before it can be opened.
            </div>
          </div>
          <ChevronDown
            className={cn(
              'h-4 w-4 shrink-0 text-muted-foreground transition-transform',
              open && 'rotate-180',
            )}
          />
        </CollapsibleTrigger>

        <CollapsibleContent>
          <div className="border-t border-border px-4 py-4">
            <ul className="space-y-3 text-sm text-foreground">
              <li className="flex gap-2">
                <span className="mt-1 h-1.5 w-1.5 shrink-0 rounded-full bg-primary" />
                <span>
                  <span className="font-medium">Checked after upload</span> — each file is
                  checked to confirm it really is the type of document it claims to be.
                </span>
              </li>
              <li className="flex gap-2">
                <span className="mt-1 h-1.5 w-1.5 shrink-0 rounded-full bg-primary" />
                <span>
                  <span className="font-medium">No programs, macros or scripts</span> — a file
                  that contains any of these is held back. This is a content check, not a full
                  antivirus scan.
                </span>
              </li>
              <li className="flex gap-2">
                <span className="mt-1 h-1.5 w-1.5 shrink-0 rounded-full bg-primary" />
                <span>
                  <span className="font-medium">What&apos;s allowed</span> — <span>{restrictionText}</span>
                </span>
              </li>
              <li className="flex gap-2">
                <span className="mt-1 h-1.5 w-1.5 shrink-0 rounded-full bg-primary" />
                <span>
                  <span className="font-medium">If a file is held back</span> — it cannot be
                  opened by anyone and the outcome is recorded. Please upload a clean copy.
                </span>
              </li>
              <li className="flex gap-2">
                <span className="mt-1 h-1.5 w-1.5 shrink-0 rounded-full bg-primary" />
                <span>
                  <span className="font-medium">Your privacy</span> — accepted files are stored
                  privately and can be opened only by people who are allowed to see them.
                </span>
              </li>
            </ul>
          </div>
        </CollapsibleContent>
      </Collapsible>
    </Card>
  );
}

export default SecurityScanningNotice;
