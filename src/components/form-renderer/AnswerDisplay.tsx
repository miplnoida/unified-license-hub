/**
 * The one read-only presentation of form answers: muted regular-weight questions, darker
 * semi-bold answers, bordered tables with a tinted header, and file rows with a type icon.
 * Wording comes from `formAnswerDisplay.ts`; file actions from `FileReviewActions`.
 */
import type { ReactNode } from 'react';
import { File, FileImage, FileSpreadsheet, FileText, History } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { FileReviewActions, type FileReviewLoader } from '@/components/shared/FileReviewActions';
import { fileExtension, fileReviewKind, type ReviewableFile } from '@/lib/fileReview';
import { formatFileSize } from '@/lib/fileSize';
import { ANSWER_DASH, ANSWER_NOT_PROVIDED, answerText, type AnswerColumn, type AnswerTextOptions } from '@/lib/formAnswerDisplay';
import { cn } from '@/lib/utils';

export function AnswerLabel({ children, className }: { children: ReactNode; className?: string }) {
  return <div className={cn('text-[13px] font-normal leading-5 text-muted-foreground', className)}>{children}</div>;
}

export function AnswerValue({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <div className={cn('text-sm font-semibold leading-6 text-foreground whitespace-pre-wrap break-words [overflow-wrap:anywhere]', className)}>
      {children}
    </div>
  );
}

export function AnswerEmpty({ text = ANSWER_NOT_PROVIDED }: { text?: string }) {
  return <span className="text-sm font-normal italic text-muted-foreground/80">{text}</span>;
}

export function AnswerText({ value, ...options }: { value: unknown } & AnswerTextOptions) {
  const text = answerText(value, options);
  return text === null ? <AnswerEmpty /> : <AnswerValue>{text}</AnswerValue>;
}

const SPREADSHEET_EXTENSIONS = new Set(['xls', 'xlsx', 'xlsm', 'xlsb', 'xlt', 'xltx', 'xltm', 'csv']);

export function AnswerFileIcon({ file, className }: { file: ReviewableFile; className?: string }) {
  const kind = fileReviewKind(file);
  const extension = fileExtension(file.name) || fileExtension(file.path);
  const base = cn('h-5 w-5 shrink-0', className);
  if (kind === 'image') return <FileImage className={cn(base, 'text-info')} aria-hidden="true" />;
  if (SPREADSHEET_EXTENSIONS.has(extension)) return <FileSpreadsheet className={cn(base, 'text-success')} aria-hidden="true" />;
  if (kind === 'pdf') return <FileText className={cn(base, 'text-destructive')} aria-hidden="true" />;
  if (kind === 'office' || kind === 'text') return <FileText className={cn(base, 'text-primary')} aria-hidden="true" />;
  return <File className={cn(base, 'text-muted-foreground')} aria-hidden="true" />;
}

export interface AnswerFileProps {
  file: ReviewableFile;
  load: FileReviewLoader;
  size?: number | null;
  version?: number | string | null;
  disabled?: boolean;
  /** Opens the file's version history; the button is shown only when given. */
  onHistory?: () => void;
  /** Tighter row for a table cell. */
  compact?: boolean;
  children?: ReactNode;
}

/** One uploaded file: type icon, original name, size, then Preview / Download as the file rule allows. */
export function AnswerFile({ file, load, size, version, disabled, onHistory, compact, children }: AnswerFileProps) {
  const details = [size ? formatFileSize(size) : null, version != null && version !== '' ? `v${version}` : null].filter(Boolean);
  const label = (file.name || '').trim() || 'file';
  return (
    <div className={cn('flex items-center gap-2.5 rounded-md border bg-card', compact ? 'px-2 py-1.5' : 'px-3 py-2')} data-answer-file>
      <AnswerFileIcon file={file} />
      <div className="min-w-0 flex-1">
        <FileReviewActions
          parts={['name', 'hint']} file={file} load={load} disabled={disabled}
          nameClassName="whitespace-normal break-all font-semibold"
        />
        {details.length > 0 && <p className="text-xs text-muted-foreground">{details.join(' · ')}</p>}
      </div>
      <FileReviewActions parts={['actions']} file={file} load={load} disabled={disabled} />
      {onHistory && (
        <Button
          type="button" variant="ghost" size="icon" className="h-7 w-7 shrink-0" onClick={onHistory}
          aria-label={`Version history for ${label}`} title="Version history"
        >
          <History className="h-3.5 w-3.5" />
        </Button>
      )}
      {children}
    </div>
  );
}

export interface AnswerTableProps<Row> {
  columns: AnswerColumn[];
  rows: Row[];
  /** Accessible name of the table, normally the question. */
  label?: string;
  /** Cell content; return undefined to show the stored value as text (or a dash when empty). */
  renderCell?: (column: AnswerColumn, row: Row, rowIndex: number) => ReactNode | undefined;
  /** Extra first column, used only for row-change markers. */
  leading?: { header: string; render: (row: Row, rowIndex: number) => ReactNode };
  rowClassName?: (row: Row, rowIndex: number) => string | undefined;
  emptyText?: string;
}

/** Entered rows under exactly the configured columns, in order; scrolls sideways when it must. */
export function AnswerTable<Row>({ columns, rows, label, renderCell, leading, rowClassName, emptyText = 'No rows entered.' }: AnswerTableProps<Row>) {
  if (rows.length === 0) return <AnswerEmpty text={emptyText} />;
  return (
    <div className="overflow-x-auto rounded-md border" data-answer-table>
      <table className="w-full border-collapse text-sm" aria-label={label}>
        <thead>
          <tr className="bg-muted/70">
            {leading && <th scope="col" className="w-24 border-b px-3 py-2 text-left text-sm font-semibold text-foreground">{leading.header}</th>}
            {columns.map((column) => (
              <th key={column.id} scope="col" className="min-w-[8rem] border-b px-3 py-2 text-left align-bottom text-sm font-semibold text-foreground">
                {column.label}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.map((row, rowIndex) => (
            <tr key={rowIndex} className={cn('border-b border-border/70 last:border-b-0', rowClassName?.(row, rowIndex))}>
              {leading && <td className="px-3 py-2 align-top">{leading.render(row, rowIndex)}</td>}
              {columns.map((column) => {
                const custom = renderCell?.(column, row, rowIndex);
                const text = custom === undefined ? answerText((row as Record<string, unknown> | null)?.[column.id], { type: column.type }) : null;
                return (
                  <td key={column.id} className="min-w-[8rem] max-w-[24rem] px-3 py-2 align-top text-sm font-medium text-foreground whitespace-pre-wrap break-words [overflow-wrap:anywhere]">
                    {custom !== undefined ? custom : text === null ? <span className="font-normal text-muted-foreground">{ANSWER_DASH}</span> : text}
                  </td>
                );
              })}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
