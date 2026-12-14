import { useMemo } from 'react';
import { sanitizePolicyHtml } from '@/lib/sanitizePolicyHtml';
import { cn } from '@/lib/utils';

/** Displays page content exactly as the public portal shows it. */
export function PolicyContent({ html, className }: { html: string; className?: string }) {
  const clean = useMemo(() => sanitizePolicyHtml(html), [html]);
  return (
    <div
      data-testid="policy-content"
      className={cn('policy-content', className)}
      dangerouslySetInnerHTML={{ __html: clean }}
    />
  );
}
