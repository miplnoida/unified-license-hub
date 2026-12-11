import { Link } from 'react-router-dom';
import { Archive, ArrowRight } from 'lucide-react';

/**
 * RET-07 — shown on the legacy Validations and Due Dates pages. Their records
 * are not read by the current filing path; current configuration lives on the
 * Returns Configuration screen.
 */
export function LegacyReturnsConfigNote() {
  return (
    <div
      data-testid="legacy-returns-config-note"
      className="flex flex-col gap-2 rounded-lg border border-amber-500/30 bg-amber-500/10 p-3 text-sm sm:flex-row sm:items-center sm:justify-between"
    >
      <div className="flex items-start gap-2">
        <Archive className="mt-0.5 h-4 w-4 shrink-0 text-amber-600" aria-hidden />
        <p className="text-foreground">
          These apply only to legacy returns. For current returns, use Returns Configuration (Return definitions and Form checks).
        </p>
      </div>
      <Link
        to="/admin/regulatory-data-model/reporting"
        className="inline-flex shrink-0 items-center gap-1 rounded-md border border-primary/30 bg-background px-2.5 py-1.5 font-medium text-primary hover:bg-primary/5"
      >
        Open Returns Configuration
        <ArrowRight className="h-3.5 w-3.5" aria-hidden />
      </Link>
    </div>
  );
}
