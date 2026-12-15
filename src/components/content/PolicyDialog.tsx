import { useEffect } from 'react';
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Button } from '@/components/ui/button';
import { Skeleton } from '@/components/ui/skeleton';
import { PolicyContent } from '@/components/content/PolicyContent';
import { usePublishedPolicyPage } from '@/hooks/useContentPages';
import { type PolicyPageKey, policyPageByKey, policyVersionLabel } from '@/lib/policyPages';
import { formatDateOnly } from '@/lib/datetime';

interface Props {
  pageKey: PolicyPageKey;
  open: boolean;
  onOpenChange: (open: boolean) => void;
}

/** The published Privacy Policy or Terms & Conditions in a popup, so a form keeps what was typed. */
export function PolicyDialog({ pageKey, open, onOpenChange }: Props) {
  const page = policyPageByKey(pageKey);
  const { data, isLoading, error, refetch } = usePublishedPolicyPage(pageKey);

  // Always show what is published at the moment the applicant opens it.
  useEffect(() => { if (open) void refetch(); }, [open, refetch]);

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="flex max-h-[85vh] w-[calc(100vw-2rem)] max-w-3xl flex-col gap-0 p-0">
        <DialogHeader className="border-b px-5 py-4 pr-12 text-left">
          <DialogTitle className="text-lg font-semibold">{data?.title || page.label}</DialogTitle>
          <DialogDescription>
            {data
              ? `${policyVersionLabel(data.version_number)}${data.published_at ? ` · Published ${formatDateOnly(data.published_at)}` : ''}`
              : page.description}
          </DialogDescription>
        </DialogHeader>
        <div className="min-h-0 flex-1 overflow-y-auto px-5 py-4" data-testid="policy-dialog-body" tabIndex={0}>
          {isLoading && (
            <div className="space-y-3" aria-busy="true">
              <Skeleton className="h-4 w-2/3" /><Skeleton className="h-4 w-full" /><Skeleton className="h-4 w-5/6" />
            </div>
          )}
          {!isLoading && error && (
            <div role="alert" className="space-y-3 text-sm">
              <p>This page could not be loaded. Please try again.</p>
              <Button variant="outline" size="sm" onClick={() => refetch()}>Try again</Button>
            </div>
          )}
          {!isLoading && !error && !data && (
            <p className="text-sm text-muted-foreground">The {page.label} has not been published yet.</p>
          )}
          {data && <PolicyContent html={data.content_html} className="sm:text-sm" />}
        </div>
        <div className="flex justify-end border-t px-5 py-3">
          <Button type="button" onClick={() => onOpenChange(false)}>Close</Button>
        </div>
      </DialogContent>
    </Dialog>
  );
}
