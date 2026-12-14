import { useEffect, useMemo, useRef, useState } from 'react';
import { useParams } from 'react-router-dom';
import Swal from 'sweetalert2';
import { toast } from 'sonner';
import { AlertCircle, Eye, ExternalLink, Loader2, Pencil, Save, Send } from 'lucide-react';
import { DashboardLayout } from '@/components/layout/DashboardLayout';
import { PageHeader } from '@/components/shared/PageHeader';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Skeleton } from '@/components/ui/skeleton';
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { PolicyRichTextEditor } from '@/components/content/PolicyRichTextEditor';
import { PolicyContent } from '@/components/content/PolicyContent';
import { useUserDynamicPermissions } from '@/hooks/usePermissions';
import {
  type ContentPageVersion,
  useContentPageVersions,
  usePublishContentVersion,
  useSaveContentDraft,
} from '@/hooks/useContentPages';
import {
  CONTENT_MODULE,
  POLICY_EMPTY_CONTENT_MESSAGE,
  POLICY_TITLE_REQUIRED_MESSAGE,
  policyContentIsEmpty,
  policyPageBySlug,
  policyStatusLabel,
} from '@/lib/policyPages';
import { sanitizePolicyHtml } from '@/lib/sanitizePolicyHtml';
import { formatDateTime } from '@/lib/datetime';
import NotFound from '@/pages/NotFound';

function StatusBadge({ status }: { status: string | null | undefined }) {
  const variant = status === 'published' ? 'default' : status === 'draft' ? 'secondary' : 'outline';
  return <Badge variant={variant}>{policyStatusLabel(status)}</Badge>;
}

function Fact({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div>
      <dt className="text-xs uppercase tracking-wide text-muted-foreground">{label}</dt>
      <dd className="mt-0.5 text-sm font-medium">{children}</dd>
    </div>
  );
}

/** Settings → Content Management → one page: edit, preview, publish and history. */
export default function ContentPageEditor() {
  const { pageSlug } = useParams();
  const page = policyPageBySlug(pageSlug);
  if (!page) return <NotFound />;
  return <Editor key={page.key} pageKey={page.key} />;
}

function Editor({ pageKey }: { pageKey: 'privacy_policy' | 'terms_conditions' }) {
  const page = policyPageBySlug(pageKey === 'privacy_policy' ? 'privacy-policy' : 'terms-and-conditions')!;
  const { hasPermission } = useUserDynamicPermissions();
  const can = (action: string) => hasPermission(CONTENT_MODULE, action);

  const { data: versions, isLoading, error, refetch } = useContentPageVersions(pageKey);
  const save = useSaveContentDraft(pageKey);
  const publish = usePublishContentVersion();

  const draft = useMemo(() => versions?.find((v) => v.status === 'draft') ?? null, [versions]);
  const published = useMemo(() => versions?.find((v) => v.status === 'published') ?? null, [versions]);
  const hasAny = (versions?.length ?? 0) > 0;

  // The copy being worked on: the draft, or a new draft started from the published version.
  const [editing, setEditing] = useState(false);
  const [title, setTitle] = useState('');
  const [content, setContent] = useState('');
  const [baseline, setBaseline] = useState({ title: '', content: '' });
  const [errors, setErrors] = useState<{ title?: string; content?: string }>({});
  const [previewOpen, setPreviewOpen] = useState(false);
  const [viewing, setViewing] = useState<ContentPageVersion | null>(null);
  const loadedFor = useRef<string | null>(null);
  const titleRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if (!versions) return;
    const source = draft ? `draft:${draft.id}:${draft.updated_at}` : published ? `published:${published.id}` : 'empty';
    if (loadedFor.current === source) return;
    loadedFor.current = source;
    if (draft) {
      setTitle(draft.title); setContent(draft.content_html);
      setBaseline({ title: draft.title, content: draft.content_html });
      setEditing(true);
    } else if (published) {
      setTitle(published.title); setContent(published.content_html);
      setBaseline({ title: published.title, content: published.content_html });
      setEditing(false);
    } else {
      setTitle(page.label); setContent('');
      setBaseline({ title: page.label, content: '' });
      setEditing(true);
    }
    setErrors({});
  }, [versions, draft, published, page.label]);

  const dirty = editing && (title !== baseline.title || content !== baseline.content);
  const canWrite = hasAny ? can('edit') : can('create');
  const busy = save.isPending || publish.isPending;

  // Leaving with unsaved work asks first.
  useEffect(() => {
    if (!dirty) return;
    const warn = (e: BeforeUnloadEvent) => { e.preventDefault(); e.returnValue = ''; };
    window.addEventListener('beforeunload', warn);
    return () => window.removeEventListener('beforeunload', warn);
  }, [dirty]);

  const handleSave = async () => {
    if (!title.trim()) {
      setErrors({ title: POLICY_TITLE_REQUIRED_MESSAGE });
      titleRef.current?.focus();
      return;
    }
    setErrors({});
    try {
      const saved = await save.mutateAsync({ title: title.trim(), contentHtml: sanitizePolicyHtml(content) });
      toast.success(`Draft saved as Version ${saved.version_number}. The public page is unchanged until you publish.`);
    } catch (e) {
      toast.error(e instanceof Error ? e.message : 'The draft could not be saved.');
    }
  };

  const handlePublish = async () => {
    if (!draft) return;
    if (policyContentIsEmpty(draft.content_html)) {
      setErrors({ content: POLICY_EMPTY_CONTENT_MESSAGE });
      return;
    }
    const answer = await Swal.fire({
      title: `Publish Version ${draft.version_number}?`,
      text: published
        ? `This replaces Version ${published.version_number} on the public ${page.label} page. The earlier version is kept in the history.`
        : `This makes the ${page.label} visible to everyone on the public portal.`,
      icon: 'question',
      showCancelButton: true,
      confirmButtonText: 'Yes, publish',
      cancelButtonText: 'Cancel',
      focusCancel: true,
      reverseButtons: true,
    });
    if (!answer.isConfirmed) return;
    try {
      const result = await publish.mutateAsync(draft.id);
      toast.success(`Version ${result.version_number} is now published on the public portal.`);
    } catch (e) {
      const message = e instanceof Error ? e.message : 'The page could not be published.';
      if (/empty/i.test(message)) setErrors({ content: POLICY_EMPTY_CONTENT_MESSAGE });
      else toast.error(message);
    }
  };

  const current = draft ?? published;

  return (
    <DashboardLayout>
      <div className="space-y-6">
        <PageHeader
          title={page.label}
          description="Edit, preview and publish this public page."
          backHref="/settings/content"
          backLabel="Content Management"
          actions={
            <Button asChild variant="outline" size="sm">
              <a href={page.publicPath} target="_blank" rel="noopener noreferrer">
                Open public page <ExternalLink className="ml-1.5 h-3.5 w-3.5" />
              </a>
            </Button>
          }
        />

        {isLoading && <Skeleton className="h-96 w-full" />}

        {error && (
          <Card className="border-destructive/40">
            <CardContent className="flex flex-wrap items-center gap-3 p-4 text-sm">
              <AlertCircle className="h-4 w-4 text-destructive" />
              <span>This page's content could not be loaded.</span>
              <Button size="sm" variant="outline" onClick={() => refetch()}>Try again</Button>
            </CardContent>
          </Card>
        )}

        {versions && (
          <>
            <Card>
              <CardContent className="p-4">
                <dl className="grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
                  <Fact label="Version">{current ? `Version ${current.version_number}` : 'Version 1 (not saved yet)'}</Fact>
                  <Fact label="Status"><StatusBadge status={editing && !draft ? (hasAny ? 'draft' : null) : current?.status} /></Fact>
                  <Fact label="Last Updated">{formatDateTime(current?.updated_at)}</Fact>
                  <Fact label="Updated By">{current?.updated_by_name || '—'}</Fact>
                  <Fact label="Published Date">{formatDateTime(published?.published_at)}</Fact>
                </dl>
                {draft && published && (
                  <p className="mt-3 text-sm text-muted-foreground">
                    Version {published.version_number} stays on the public portal until this draft is published.
                  </p>
                )}
              </CardContent>
            </Card>

            <Card>
              <CardHeader>
                <CardTitle className="text-base">{editing ? 'Draft content' : 'Published content'}</CardTitle>
                <CardDescription>
                  {editing
                    ? 'Saving keeps your work as a draft. Only publishing changes the public page.'
                    : 'This is what the public portal shows now. Editing starts a new draft and leaves this version live.'}
                </CardDescription>
              </CardHeader>
              <CardContent className="space-y-4">
                {editing ? (
                  <>
                    <div className="space-y-1.5">
                      <Label htmlFor="content-title">Page Title <span className="text-destructive">*</span></Label>
                      <Input
                        id="content-title"
                        ref={titleRef}
                        value={title}
                        maxLength={200}
                        disabled={!canWrite || busy}
                        aria-invalid={!!errors.title}
                        aria-describedby={errors.title ? 'content-title-error' : undefined}
                        className={errors.title ? 'border-destructive' : undefined}
                        onChange={(e) => { setTitle(e.target.value); setErrors((p) => ({ ...p, title: undefined })); }}
                      />
                      {errors.title && <p id="content-title-error" className="text-sm text-destructive">{errors.title}</p>}
                    </div>
                    <div className="space-y-1.5">
                      <Label>Content</Label>
                      <PolicyRichTextEditor
                        value={content}
                        disabled={!canWrite || busy}
                        invalid={!!errors.content}
                        describedBy={errors.content ? 'content-body-error' : undefined}
                        onChange={(html) => { setContent(html); setErrors((p) => ({ ...p, content: undefined })); }}
                      />
                      {errors.content && <p id="content-body-error" role="alert" className="text-sm text-destructive">{errors.content}</p>}
                    </div>
                    {!canWrite && (
                      <p className="text-sm text-muted-foreground">
                        Your role can view this content but not change it.
                      </p>
                    )}
                  </>
                ) : (
                  <div className="rounded-md border p-4">
                    <h2 className="mb-4 text-xl font-semibold">{published?.title}</h2>
                    <PolicyContent html={published?.content_html ?? ''} />
                  </div>
                )}

                <div className="flex flex-wrap items-center gap-2 border-t pt-4">
                  {!editing && can('edit') && (
                    <Button onClick={() => setEditing(true)} data-rbac="content_management.edit">
                      <Pencil className="mr-2 h-4 w-4" /> Edit (creates a new draft)
                    </Button>
                  )}
                  {editing && canWrite && (
                    <Button onClick={handleSave} disabled={busy || (!dirty && !!draft)} data-rbac={hasAny ? 'content_management.edit' : 'content_management.create'}>
                      {save.isPending ? <Loader2 className="mr-2 h-4 w-4 animate-spin" /> : <Save className="mr-2 h-4 w-4" />}
                      Save as Draft
                    </Button>
                  )}
                  {editing && can('preview') && (
                    <Button variant="outline" onClick={() => setPreviewOpen(true)} disabled={busy} data-rbac="content_management.preview">
                      <Eye className="mr-2 h-4 w-4" /> Preview
                    </Button>
                  )}
                  {editing && can('publish') && (
                    <Button variant="default" onClick={handlePublish} disabled={busy || !draft || dirty} data-rbac="content_management.publish">
                      {publish.isPending ? <Loader2 className="mr-2 h-4 w-4 animate-spin" /> : <Send className="mr-2 h-4 w-4" />}
                      Publish
                    </Button>
                  )}
                  {editing && !draft && published && (
                    <Button
                      variant="ghost"
                      disabled={busy}
                      onClick={() => { setTitle(baseline.title); setContent(baseline.content); setEditing(false); setErrors({}); }}
                    >
                      Cancel
                    </Button>
                  )}
                  {editing && can('publish') && (!draft || dirty) && (
                    <span className="text-sm text-muted-foreground">Save the draft before publishing.</span>
                  )}
                </div>
              </CardContent>
            </Card>

            {can('view_history') && (
              <Card>
                <CardHeader>
                  <CardTitle className="text-base">Version history</CardTitle>
                  <CardDescription>Every version of this page and when it was published.</CardDescription>
                </CardHeader>
                <CardContent>
                  {versions.length === 0 ? (
                    <p className="text-sm text-muted-foreground">No versions have been saved yet.</p>
                  ) : (
                    <div className="overflow-x-auto">
                      <Table>
                        <TableHeader>
                          <TableRow>
                            <TableHead>Version</TableHead>
                            <TableHead>Status</TableHead>
                            <TableHead>Page Title</TableHead>
                            <TableHead>Last Updated</TableHead>
                            <TableHead>Updated By</TableHead>
                            <TableHead>Published Date</TableHead>
                            <TableHead>Published By</TableHead>
                            <TableHead className="text-right">Actions</TableHead>
                          </TableRow>
                        </TableHeader>
                        <TableBody>
                          {versions.map((v) => (
                            <TableRow key={v.id}>
                              <TableCell className="font-medium">Version {v.version_number}</TableCell>
                              <TableCell><StatusBadge status={v.status} /></TableCell>
                              <TableCell>{v.title}</TableCell>
                              <TableCell className="whitespace-nowrap">{formatDateTime(v.updated_at)}</TableCell>
                              <TableCell>{v.updated_by_name || '—'}</TableCell>
                              <TableCell className="whitespace-nowrap">{formatDateTime(v.published_at)}</TableCell>
                              <TableCell>{v.published_by_name || '—'}</TableCell>
                              <TableCell className="text-right">
                                <Button size="sm" variant="ghost" onClick={() => setViewing(v)}>
                                  <Eye className="mr-1.5 h-4 w-4" /> View
                                </Button>
                              </TableCell>
                            </TableRow>
                          ))}
                        </TableBody>
                      </Table>
                    </div>
                  )}
                </CardContent>
              </Card>
            )}
          </>
        )}
      </div>

      <Dialog open={previewOpen} onOpenChange={setPreviewOpen}>
        <DialogContent className="max-h-[85vh] max-w-3xl overflow-y-auto">
          <DialogHeader>
            <DialogTitle>Preview — {title || page.label}</DialogTitle>
            <DialogDescription>How this draft will look on the public portal. It is not published.</DialogDescription>
          </DialogHeader>
          {policyContentIsEmpty(content)
            ? <p className="text-sm text-muted-foreground">There is no content to preview yet.</p>
            : <PolicyContent html={content} />}
        </DialogContent>
      </Dialog>

      <Dialog open={!!viewing} onOpenChange={(open) => { if (!open) setViewing(null); }}>
        <DialogContent className="max-h-[85vh] max-w-3xl overflow-y-auto">
          <DialogHeader>
            <DialogTitle>{viewing?.title}</DialogTitle>
            <DialogDescription>
              Version {viewing?.version_number} · {policyStatusLabel(viewing?.status)}
            </DialogDescription>
          </DialogHeader>
          {viewing && (policyContentIsEmpty(viewing.content_html)
            ? <p className="text-sm text-muted-foreground">This version has no content.</p>
            : <PolicyContent html={viewing.content_html} />)}
        </DialogContent>
      </Dialog>
    </DashboardLayout>
  );
}
