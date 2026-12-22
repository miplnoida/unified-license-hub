import { useUserDynamicPermissions } from '@/hooks/usePermissions';
import { useMemo, useState } from 'react';
import { formatDateTime } from '@/lib/datetime';
import { useSiteSettings } from '@/contexts/SiteSettingsContext';
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription } from '@/components/ui/dialog';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table';
import { Card, CardContent } from '@/components/ui/card';
import { FileSpreadsheet, FileText, FileJson, FileDown, ExternalLink, Printer } from 'lucide-react';
import { Link } from 'react-router-dom';
import { ReportLetterhead } from './ReportLetterhead';
import type { ReportRun, ReportSource } from '../types';
import { exportToCsv, exportToJson, exportToPdf, exportToXlsx, sanitizeFilename, safeRows } from '../services/exportService';
import { logExport } from '../services/reportService';
import { authorizedExport } from '@/lib/rbac/authorizedExport';
import { useToast } from '@/hooks/use-toast';
import { useReportSources, useReportOptions, useReportSourceColumns } from '../hooks/useReportMetadata';
import { buildLabelMap, labelFor } from '../lib/columnLabels';
import { buildReportProvenance, reconcileExport } from '../lib/reportProvenance';
import { logExport as logExportRegistry } from '@/lib/exportAudit';

interface Props {
  run: ReportRun | null;
  open: boolean;
  onOpenChange: (o: boolean) => void;
}

const PAGE_SIZE = 20;

/** Fallback route map used if the source has no `source_routes` configured. */
const FALLBACK_ROUTES: Partial<Record<ReportSource, { detailPath: string; idColumn: string }>> = {
  applications: { detailPath: '/applications/:id', idColumn: 'id' },
  licenses: { detailPath: '/licenses/:id', idColumn: 'id' },
  complaints: { detailPath: '/complaints', idColumn: 'id' },
  compliance_returns: { detailPath: '/returns/filings/legacy/:id', idColumn: 'id' },
  return_filings: { detailPath: '/returns/filings/:id', idColumn: 'filing_id' },
};

function resolveRoute(
  source: ReportSource | undefined,
  row: Record<string, unknown>,
  sourceRoutes: Record<string, unknown> | undefined,
): string | null {
  const cfg = (sourceRoutes && sourceRoutes.detailPath ? sourceRoutes : FALLBACK_ROUTES[source as ReportSource]) as
    | { detailPath: string; idColumn: string } | undefined;
  if (!cfg?.detailPath) return null;
  const idVal = row[cfg.idColumn || 'id'];
  if (idVal == null || idVal === '') return null;
  return cfg.detailPath.replace(/:(\w+)/g, (_, k) => String(row[k] ?? idVal));
}

export function ReportPreviewDialog({ run, open, onOpenChange }: Props) {
  const { toast } = useToast();
  const { branding } = useSiteSettings();
  const { hasPermission } = useUserDynamicPermissions();
  const canExport = hasPermission('report_management', 'export');
  const [page, setPage] = useState(0);
  const { data: sources = [] } = useReportSources();
  const { data: exportFormats = [] } = useReportOptions('export_format');
  const { data: sourceColumns = [] } = useReportSourceColumns(run?.source as string | undefined);
  const labels = useMemo(() => buildLabelMap(sourceColumns), [sourceColumns]);
  const activeSource = sources.find((s) => s.sourceKey === run?.source);
  const sourceRoutes = activeSource?.sourceRoutes as Record<string, unknown> | undefined;
  const rows = useMemo(() => (run ? safeRows(run.rows) : []), [run]);
  const headers = useMemo(() => {
    const set = new Set<string>();
    rows.slice(0, 50).forEach((r) => Object.keys(r).forEach((k) => set.add(k)));
    return Array.from(set);
  }, [rows]);
  const totalPages = Math.max(1, Math.ceil(rows.length / PAGE_SIZE));
  const pageRows = rows.slice(page * PAGE_SIZE, (page + 1) * PAGE_SIZE);

  if (!run) return null;
  const fname = sanitizeFilename(run.name);
  const filterEntries = Object.entries(run.filters || {}).filter(([, v]) => v != null && v !== '');
  const summary = run.summary || {};
  const groupSummary = (summary as any).groups as Record<string, number> | undefined;

  const handleExport = async (fmt: 'csv' | 'xlsx' | 'json' | 'pdf') => {
    try {
      await authorizedExport('report_management', 'export', { run_id: run.id, fmt, rows: run.rowCount });
    } catch (e: any) {
      toast({ title: 'Not authorized', description: e?.message || 'You lack permission to export reports.', variant: 'destructive' });
      return;
    }
    const provenance = await buildReportProvenance(run);
    const recon = reconcileExport(rows, safeRows(run.rows));
    if (!recon.ok) {
      toast({
        title: 'Export blocked',
        description: `Payload does not match the screen (screen ${recon.screenRows} rows vs payload ${recon.payloadRows} rows).`,
        variant: 'destructive',
      });
      return;
    }
    if (fmt === 'csv') exportToCsv(run.rows, fname, labels, provenance);
    else if (fmt === 'xlsx') exportToXlsx(run.rows, fname, labels, provenance);
    else if (fmt === 'pdf') await exportToPdf(run.rows, fname, run.name, labels, provenance);
    else exportToJson(run.rows, fname, provenance);
    await logExportRegistry({
      dataset: (run.source as string) || 'report_runs',
      format: fmt,
      rowCount: run.rowCount,
      filters: { ...(run.filters || {}), report: run.name, as_of: provenance.asOfPeriod },
      moduleKey: 'report_management',
      justification: `Governed report export: ${run.name} (${fmt.toUpperCase()}), as-of ${provenance.asOfPeriod}`,
      payload: JSON.stringify({ provenance, rowCount: run.rowCount }),
    });
    const logged = await logExport(run.id, fmt, run.rowCount);
    if (!logged) {
      toast({ title: 'Export completed', description: 'The file downloaded, but the audit log entry failed to record.', variant: 'destructive' });
    } else {
      toast({ title: 'Export ready', description: `${run.name}.${fmt} downloaded.` });
    }
  };

  const handlePrint = async () => {
    try {
      await authorizedExport('report_management', 'export', { run_id: run.id, fmt: 'print', rows: run.rowCount });
    } catch (e: any) {
      toast({ title: 'Not authorized', description: e?.message || 'You lack permission to export reports.', variant: 'destructive' });
      return;
    }
    const logged = await logExport(run.id, 'pdf', run.rowCount);
    if (!logged) {
      toast({ title: 'Print started', description: 'The audit log entry for this export failed to record.', variant: 'destructive' });
    }
    window.print();
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="max-w-6xl print:max-w-full print:shadow-none">
        <ReportLetterhead />
        <DialogHeader>
          <DialogTitle>{run.name}</DialogTitle>
          <DialogDescription className="sr-only">
            {run.category} report generated {formatDateTime(run.generatedAt)} with {run.rowCount} rows.
          </DialogDescription>
          <div className="flex flex-wrap items-center gap-2 text-xs text-muted-foreground">
            <Badge variant="secondary">{run.category}</Badge>
            {run.source && <Badge variant="outline">{run.source}</Badge>}
            <span>Generated: {formatDateTime(run.generatedAt)}</span>
            <span>·</span>
            <span>{run.rowCount} rows</span>
            {run.durationMs != null && <span>· {run.durationMs}ms</span>}
          </div>
        </DialogHeader>

        <div className="space-y-4 print:space-y-2" id="report-preview-printable">
          {(filterEntries.length > 0 || (run.selectedColumns && run.selectedColumns.length > 0) || run.groupBy || run.sortBy) && (
            <Card>
              <CardContent className="py-3 text-xs space-y-2">
                {filterEntries.length > 0 && (
                  <div className="flex flex-wrap gap-2">
                    <span className="text-muted-foreground">Filters:</span>
                    {filterEntries.map(([k, v]) => (
                      <Badge key={k} variant="outline">{k}: {String(v)}</Badge>
                    ))}
                  </div>
                )}
                {run.selectedColumns && run.selectedColumns.length > 0 && (
                  <div className="flex flex-wrap gap-2">
                    <span className="text-muted-foreground">Columns:</span>
                    {run.selectedColumns.map((c) => <Badge key={c} variant="outline">{c}</Badge>)}
                  </div>
                )}
                {(run.groupBy || run.sortBy) && (
                  <div className="flex flex-wrap gap-2">
                    {run.groupBy && <Badge variant="outline">Group by: {run.groupBy}</Badge>}
                    {run.sortBy && <Badge variant="outline">Sort: {run.sortBy} {run.sortDir || 'asc'}</Badge>}
                  </div>
                )}
              </CardContent>
            </Card>
          )}

          {groupSummary && Object.keys(groupSummary).length > 0 && (
            <div className="grid grid-cols-2 md:grid-cols-4 gap-2">
              {Object.entries(groupSummary).slice(0, 8).map(([k, v]) => (
                <Card key={k}>
                  <CardContent className="py-3">
                    <p className="text-xs text-muted-foreground truncate">{k}</p>
                    <p className="text-xl font-semibold">{v}</p>
                  </CardContent>
                </Card>
              ))}
            </div>
          )}

          {canExport ? (
          <div className="flex flex-wrap gap-2 print:hidden">
            {exportFormats.map((f) => {
              if (f.value === 'pdf') {
                return (
                  <Button data-rbac="report_management.export" key={f.value} size="sm" variant="outline" onClick={() => handleExport('pdf')}>
                    <FileText className="h-3 w-3 mr-1" />PDF
                  </Button>
                );
              }
              const Icon = f.value === 'csv' ? FileSpreadsheet : f.value === 'json' ? FileJson : FileDown;
              return (
                <Button key={f.value} size="sm" variant="outline" onClick={() => handleExport(f.value as any)}>
                  <Icon className="h-3 w-3 mr-1" />{f.label}
                </Button>
              );
            })}
            <Button data-rbac="report_management.export" size="sm" variant="outline" onClick={handlePrint}><Printer className="h-3 w-3 mr-1" />Print</Button>
          </div>
          ) : (
            <p className="text-xs text-muted-foreground print:hidden">Your role can view this report but not export or print it.</p>
          )}

          <div className="border rounded-md max-h-[50vh] overflow-auto print:max-h-none print:overflow-visible">
            {rows.length === 0 ? (
              <div className="p-8 text-center text-sm text-muted-foreground">No data in this report.</div>
            ) : (
              <Table>
                <TableHeader>
                  <TableRow>
                    {headers.map((h) => <TableHead key={h} className="whitespace-nowrap text-xs">{labelFor(h, labels)}</TableHead>)}
                    <TableHead className="text-xs print:hidden">Open</TableHead>
                  </TableRow>
                </TableHeader>
                <TableBody>
                  {pageRows.map((r, i) => {
                    const route = resolveRoute(run.source, r as any, sourceRoutes);
                    return (
                      <TableRow key={i}>
                        {headers.map((h) => (
                          <TableCell key={h} className="whitespace-nowrap text-xs max-w-[260px] truncate">
                            {r[h] == null ? '' : typeof r[h] === 'object' ? JSON.stringify(r[h]) : String(r[h])}
                          </TableCell>
                        ))}
                        <TableCell className="text-xs print:hidden">
                          {route ? (
                            <Link to={route} className="text-primary inline-flex items-center gap-1 hover:underline">
                              <ExternalLink className="h-3 w-3" />Open
                            </Link>
                          ) : null}
                        </TableCell>
                      </TableRow>
                    );
                  })}
                </TableBody>
              </Table>
            )}
          </div>

          {rows.length > PAGE_SIZE && (
            <div className="flex items-center justify-end gap-2 text-xs print:hidden">
              <span className="text-muted-foreground">Page {page + 1} of {totalPages}</span>
              <Button data-rbac="report_management.create" size="sm" variant="outline" disabled={page === 0} onClick={() => setPage((p) => Math.max(0, p - 1))}>Prev</Button>
              <Button size="sm" variant="outline" disabled={page + 1 >= totalPages} onClick={() => setPage((p) => Math.min(totalPages - 1, p + 1))}>Next</Button>
            </div>
          )}

          <div className="hidden print:block text-[10px] text-muted-foreground pt-4 border-t">
            {branding.site_name} · Confidential · Generated {formatDateTime(run.generatedAt)}
          </div>
        </div>
      </DialogContent>
    </Dialog>
  );
}
