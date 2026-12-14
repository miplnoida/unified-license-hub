/**
 * Public Privacy Policy and Terms & Conditions pages. They show only the
 * version an administrator has published; nothing here is written in code.
 */
import { useEffect } from 'react';
import { LandingNav } from '@/components/landing/LandingNav';
import { LandingFooter } from '@/components/landing/LandingFooter';
import { Button } from '@/components/ui/button';
import { Skeleton } from '@/components/ui/skeleton';
import { PolicyContent } from '@/components/content/PolicyContent';
import { usePublishedPolicyPage } from '@/hooks/useContentPages';
import { type PolicyPageKey, policyPageByKey } from '@/lib/policyPages';
import { formatDateOnly } from '@/lib/datetime';

export default function PolicyPage({ pageKey }: { pageKey: PolicyPageKey }) {
  const page = policyPageByKey(pageKey);
  const { data, isLoading, error, refetch } = usePublishedPolicyPage(pageKey);
  const title = data?.title || page.label;

  useEffect(() => {
    const previous = document.title;
    document.title = title;
    return () => { document.title = previous; };
  }, [title]);

  return (
    <div className="min-h-screen bg-background text-foreground">
      <LandingNav />
      <main>
        <section className="border-b bg-muted/40">
          <div className="mx-auto max-w-4xl px-4 py-8 sm:px-6 sm:py-10">
            <h1 className="text-2xl font-bold tracking-tight sm:text-4xl">{title}</h1>
            {data?.published_at && (
              <p className="mt-2 text-sm text-muted-foreground">Last updated: {formatDateOnly(data.published_at)}</p>
            )}
          </div>
        </section>

        <section className="mx-auto max-w-4xl px-4 py-8 sm:px-6 sm:py-10">
          {isLoading && (
            <div className="space-y-3" aria-busy="true">
              <Skeleton className="h-5 w-2/3" /><Skeleton className="h-5 w-full" /><Skeleton className="h-5 w-5/6" />
            </div>
          )}
          {error && (
            <div role="alert" className="space-y-3">
              <p>This page could not be loaded. Please try again.</p>
              <Button variant="outline" onClick={() => refetch()}>Try again</Button>
            </div>
          )}
          {!isLoading && !error && !data && (
            <p className="text-muted-foreground">The {page.label} has not been published yet.</p>
          )}
          {data && <article><PolicyContent html={data.content_html} /></article>}
        </section>
      </main>
      <LandingFooter />
    </div>
  );
}
