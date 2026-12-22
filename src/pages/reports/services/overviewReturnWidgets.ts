import type { ReportDashboardWidget } from './reportMetadataService';

/** Adapt only the original executive defaults; historical ad-hoc and scheduled reports remain historical. */
export function canonicalOverviewWidget(widget: ReportDashboardWidget): ReportDashboardWidget {
  if (widget.sourceKey !== 'compliance_returns') return widget;
  if (widget.widgetKey === 'overdue_returns') return {
    ...widget, title: 'Overdue regulatory filings', sourceKey: 'return_filings',
    metricConfig: { type: 'count', filter: { is_overdue: true } },
  };
  if (widget.widgetKey === 'compliance_rate') return {
    ...widget, title: 'Accepted filings / all filings', sourceKey: 'return_filings',
    metricConfig: { type: 'ratio', numerator: { status: 'ACCEPTED' }, denominator: {} },
  };
  if (widget.widgetKey === 'compliance_returns_status') return {
    ...widget, title: 'Regulatory filings by status', sourceKey: 'return_filings',
    metricConfig: { type: 'group_by', column: 'status' },
  };
  return widget;
}

/**
 * The list a figure opens must be the records the figure counted: the status
 * rule of the figure itself wins over a separately stored drill-down filter.
 */
export function drilldownFiltersFor(widget: ReportDashboardWidget): Record<string, unknown> {
  const stored = { ...((widget.drilldownFilters || {}) as Record<string, unknown>) };
  const metric = ((widget.metricConfig || {}) as any).filter as { status?: string; status_in?: string[] } | undefined;
  if (metric?.status_in?.length) stored.status = [...metric.status_in];
  else if (metric?.status) stored.status = metric.status;
  return stored;
}
