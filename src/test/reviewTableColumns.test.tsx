import { describe, it, expect } from 'vitest';
import { render, screen, within } from '@testing-library/react';
import { ReviewAcknowledgement } from '@/components/applications/ReviewAcknowledgement';

type Row = Record<string, string>;
const pair = (current: Row | null, i: number, status = 'unchanged', original: Row | null = null) =>
  ({ current, original, currentIndex: i, originalIndex: original ? i : null, status }) as any;

const boardColumns = [
  { id: 'name', label: 'Full name' },
  { id: 'position', label: 'Position' },
  { id: 'appointed', label: 'Date appointed' },
  { id: 'term_ends', label: 'Term ends' },
];
const boardRows: Row[] = [
  { name: 'Elon_Arti', position: 'Chairperson', appointed: '2010-07-02' },
  { name: 'Jack_Arti', position: 'Director', appointed: '2015-05-06', term_ends: '2020-08-07' },
];

const renderTable = (tableColumns: { id: string; label: string }[], tablePairs: any[]) =>
  render(
    <ReviewAcknowledgement
      mode="readonly"
      onAcknowledge={() => {}}
      sections={[{
        title: 'Credit Union Profile',
        fields: [
          { label: 'Number of directors on the board', value: '2' },
          { label: 'Board of directors', value: `${tablePairs.length} row(s)`, type: 'table', tableColumns, tablePairs },
        ],
      }]}
    />,
  );

const headers = () => screen.getAllByRole('columnheader').map((h) => h.textContent);

describe('review table columns', () => {
  it('shows exactly the configured columns, in order, with no Status column', () => {
    renderTable(boardColumns, boardRows.map((r, i) => pair(r, i)));
    expect(headers()).toEqual(['Full name', 'Position', 'Date appointed', 'Term ends']);
    expect(screen.getByText('Number of directors on the board')).toBeInTheDocument();
  });

  it('shows a dash in a blank Term ends cell so answers stay under their headers', () => {
    renderTable(boardColumns, boardRows.map((r, i) => pair(r, i)));
    const cells = within(screen.getAllByRole('row')[1]).getAllByRole('cell').map((c) => c.textContent);
    expect(cells).toEqual(['Elon_Arti', 'Chairperson', '2010-07-02', '—']);
  });

  it('shows Status when the form author configured it as a column', () => {
    const cols = [{ id: 'branch', label: 'Branch name' }, { id: 'status', label: 'Status' }];
    renderTable(cols, [pair({ branch: 'Main Street', status: 'Open' }, 0)]);
    expect(headers()).toEqual(['Branch name', 'Status']);
    const cells = within(screen.getAllByRole('row')[1]).getAllByRole('cell').map((c) => c.textContent);
    expect(cells).toEqual(['Main Street', 'Open']);
  });

  it('adds a Change marker only when a row differs from the earlier answers', () => {
    renderTable(boardColumns, [
      pair(boardRows[0], 0),
      pair(boardRows[1], 1, 'edited', { ...boardRows[1], position: 'Secretary' }),
    ]);
    expect(headers()).toEqual(['Change', 'Full name', 'Position', 'Date appointed', 'Term ends']);
    expect(screen.getByText('Was: Secretary')).toBeInTheDocument();
  });
});
