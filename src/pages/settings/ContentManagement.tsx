import { Link } from 'react-router-dom';
import { AlertCircle, ExternalLink, FileText } from 'lucide-react';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Skeleton } from '@/components/ui/skeleton';
import { useContentPageVersions } from '@/hooks/useContentPages';
import { POLICY_PAGES, policyStatusLabel } from '@/lib/policyPages';
import { formatDateTime } from '@/lib/datetime';

/** Settings → Content Management: the two managed public pages. */
export default function ContentManagement() {
  const { data: versions, isLoading, error, refetch } = useContentPageVersions();

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <PageHeader
          title="Content Management"
          description="Manage the Privacy Policy and Terms & Conditions shown on the public portal."
          backHref="/settings"
          backLabel="Settings"
        />

        {error && (
          <Card className="border-destructive/40">
            <CardContent className="flex flex-wrap items-center gap-3 p-4 text-sm">
              <AlertCircle className="h-4 w-4 text-destructive" />
              <span>The page list could not be loaded. No status is shown until it loads.</span>
              <Button size="sm" variant="outline" onClick={() => refetch()}>Try again</Button>
            </CardContent>
          </Card>
        )}

        <div className="grid gap-4 md:grid-cols-2">
          {POLICY_PAGES.map((page) => {
            const own = (versions ?? []).filter((v) => v.page_key === page.key);
            const published = own.find((v) => v.status === 'published');
            const draft = own.find((v) => v.status === 'draft');
            return (
              <Card key={page.key} data-testid={`content-card-${page.key}`}>
                <CardHeader className="pb-3">
                  <div className="flex items-center gap-3">
                    <div className="flex h-10 w-10 items-center justify-center rounded-lg bg-primary/10 text-primary">
                      <FileText className="h-5 w-5" />
                    </div>
                    <div>
                      <CardTitle className="text-base">{page.label}</CardTitle>
                      <CardDescription>{page.description}</CardDescription>
                    </div>
                  </div>
                </CardHeader>
                <CardContent className="space-y-4">
                  {isLoading ? (
                    <Skeleton className="h-12 w-full" />
                  ) : !error && (
                    <dl className="space-y-1.5 text-sm">
                      <div className="flex flex-wrap items-center gap-2">
                        <dt className="text-muted-foreground">Public portal:</dt>
                        <dd>
                          {published
                            ? <Badge>Published · Version {published.version_number}</Badge>
                            : <Badge variant="outline">Not published</Badge>}
                        </dd>
                      </div>
                      {draft && (
                        <div className="flex flex-wrap items-center gap-2">
                          <dt className="text-muted-foreground">In preparation:</dt>
                          <dd><Badge variant="secondary">{policyStatusLabel('draft')} · Version {draft.version_number}</Badge></dd>
                        </div>
                      )}
                      {(draft ?? published) && (
                        <div className="text-muted-foreground">
                          Last updated {formatDateTime((draft ?? published)!.updated_at)} by {(draft ?? published)!.updated_by_name || '—'}
                        </div>
                      )}
                    </dl>
                  )}
                  <div className="flex flex-wrap gap-2">
                    <Button asChild size="sm"><Link to={page.adminPath}>Manage</Link></Button>
                    <Button asChild size="sm" variant="outline">
                      <a href={page.publicPath} target="_blank" rel="noopener noreferrer">
                        Open public page <ExternalLink className="ml-1.5 h-3.5 w-3.5" />
                      </a>
                    </Button>
                  </div>
                </CardContent>
              </Card>
            );
          })}
        </div>
      </div>
    </DashboardLayout>
  );
}
