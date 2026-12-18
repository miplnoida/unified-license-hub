import { describe, expect, it, vi, beforeEach, afterEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import {
  rfiDueDateError,
  rfiItemDueDateError,
  RFI_DUE_DATE_PAST_MESSAGE,
  RFI_ITEM_DUE_DATE_AFTER_OVERALL_MESSAGE,
} from '@/lib/rfiDueDate';
import { RaiseRfiDialog } from '@/components/applications/RaiseRfiDialog';

const raise = vi.hoisted(() => vi.fn());
vi.mock('@/lib/applicationLifecycleGovernedOps', () => ({ applicationRfiRaise: raise }));
vi.mock('@/hooks/useRfiAutoSuggestions', () => ({ useRfiAutoSuggestions: () => ({ data: [], isLoading: false }) }));
vi.mock('@/hooks/useAuditLog', () => ({ logAction: vi.fn() }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { from: () => ({ select: () => ({ eq: () => ({ maybeSingle: async () => ({ data: null }) }) }) }) } }));

describe('RFI overall due date', () => {
  beforeEach(() => { vi.useFakeTimers({ toFake: ['Date'] }); vi.setSystemTime(new Date(2026, 11, 18, 15)); raise.mockReset(); raise.mockResolvedValue({ id: 'rfi' }); });
  afterEach(() => vi.useRealTimers());
  it('rejects the reported past date', () => expect(rfiDueDateError('2026-07-29')).toBe(RFI_DUE_DATE_PAST_MESSAGE));
  it.each(['', '2026-12-18', '2026-12-19'])('accepts optional/today/future date %s', date => expect(rfiDueDateError(date)).toBeNull());
  it('rejects the reported item date later than its overall deadline', () => {
    expect(rfiItemDueDateError('2026-10-05', '2026-09-01')).toBe(RFI_ITEM_DUE_DATE_AFTER_OVERALL_MESSAGE);
  });
  it.each([
    ['2026-09-01', '2026-09-01'],
    ['2026-08-31', '2026-09-01'],
    ['2026-10-05', ''],
    ['', '2026-09-01'],
  ])('accepts item date %s with overall date %s', (item, overall) => {
    expect(rfiItemDueDateError(item, overall)).toBeNull();
  });
  it('shows an inline error and does not raise an RFI with a past date', async () => {
    render(<RaiseRfiDialog applicationId="app" raisedBy="officer" open initialItems={[{ prompt: 'Provide the revised schedule' }]} />);
    const input = screen.getByLabelText('Overall due date');
    expect(input).toHaveAttribute('placeholder', 'yyyy-mm-dd');
    fireEvent.change(input, { target: { value: '2026-07-29' } });
    expect(screen.getByRole('alert')).toHaveTextContent(RFI_DUE_DATE_PAST_MESSAGE);
    fireEvent.click(screen.getByRole('button', { name: /^Raise RFI$/ }));
    expect(raise).not.toHaveBeenCalled();
    fireEvent.change(input, { target: { value: '2026-12-18' } });
    expect(screen.queryByRole('alert')).toBeNull();
    fireEvent.click(screen.getByRole('button', { name: /^Raise RFI$/ }));
    await waitFor(() => expect(raise).toHaveBeenCalledWith(expect.objectContaining({ due_at: '2026-12-18T00:00:00.000Z' })));
  });
  it('rechecks at submission when the date becomes past while the dialog is open', () => {
    render(<RaiseRfiDialog applicationId="app" raisedBy="officer" open initialItems={[{ prompt: 'Provide the revised schedule' }]} />);
    fireEvent.change(screen.getByLabelText('Overall due date'), { target: { value: '2026-12-18' } });
    vi.setSystemTime(new Date(2026, 11, 19, 1));
    fireEvent.click(screen.getByRole('button', { name: /^Raise RFI$/ }));
    expect(raise).not.toHaveBeenCalled();
    expect(screen.getByRole('alert')).toHaveTextContent(RFI_DUE_DATE_PAST_MESSAGE);
  });
  it('opens the overall calendar on one click and disables past days', () => {
    render(<RaiseRfiDialog applicationId="app" raisedBy="officer" open />);
    fireEvent.click(screen.getByRole('button', { name: 'Open Overall due date calendar' }));
    expect(screen.getByRole('grid')).toBeVisible();
    expect(screen.getByRole('gridcell', { name: /^17$/ })).toBeDisabled();
    fireEvent.click(screen.getByRole('gridcell', { name: /^19$/ }));
    expect(screen.getByLabelText('Overall due date')).toHaveValue('2026-12-19');
    expect(screen.queryByRole('grid')).toBeNull();
    fireEvent.click(screen.getByLabelText('Overall due date'));
    expect(screen.getByRole('grid')).toBeVisible();
  });
  it('opens the item calendar on one click without changing its date rules', () => {
    render(<RaiseRfiDialog applicationId="app" raisedBy="officer" open />);
    fireEvent.click(screen.getByRole('button', { name: 'Open Item 1 due date calendar' }));
    expect(screen.getByRole('grid')).toBeVisible();
    fireEvent.click(screen.getByRole('gridcell', { name: /^17$/ }));
    expect(screen.getByLabelText('Item due date')).toHaveValue('2026-12-17');
  });
  it('blocks the reported date combination and accepts an item on the overall deadline', async () => {
    vi.setSystemTime(new Date(2026, 7, 15, 15));
    render(<RaiseRfiDialog applicationId="app" raisedBy="officer" open initialItems={[{ prompt: 'Provide the revised schedule' }]} />);
    const overall = screen.getByLabelText('Overall due date');
    const item = screen.getByLabelText('Item due date');
    fireEvent.change(item, { target: { value: '2026-10-05' } });
    fireEvent.change(overall, { target: { value: '2026-09-01' } });
    expect(screen.getByRole('alert')).toHaveTextContent(RFI_ITEM_DUE_DATE_AFTER_OVERALL_MESSAGE);
    const button = screen.getByRole('button', { name: /^Raise RFI$/ });
    expect(button).toBeDisabled();
    fireEvent.click(button);
    expect(raise).not.toHaveBeenCalled();
    fireEvent.change(item, { target: { value: '2026-09-01' } });
    expect(screen.queryByRole('alert')).toBeNull();
    expect(button).toBeEnabled();
    fireEvent.click(button);
    await waitFor(() => expect(raise).toHaveBeenCalledWith(expect.objectContaining({
      due_at: '2026-09-01T00:00:00.000Z',
      items: [expect.objectContaining({ item_due_at: '2026-09-01T00:00:00.000Z' })],
    })));
  });
  it('disables calendar days after the overall deadline', () => {
    render(<RaiseRfiDialog applicationId="app" raisedBy="officer" open />);
    fireEvent.change(screen.getByLabelText('Overall due date'), { target: { value: '2026-12-19' } });
    fireEvent.click(screen.getByRole('button', { name: 'Open Item 1 due date calendar' }));
    expect(screen.getByRole('gridcell', { name: /^20$/ })).toBeDisabled();
    fireEvent.click(screen.getByRole('gridcell', { name: /^19$/ }));
    expect(screen.getByLabelText('Item due date')).toHaveValue('2026-12-19');
    expect(screen.queryByRole('alert')).toBeNull();
  });
  it('marks required item fields with red asterisks and leaves optional fields unmarked', () => {
    render(<RaiseRfiDialog applicationId="app" raisedBy="officer" open />);
    const prompt = screen.getByLabelText('Information required *');
    const responseType = screen.getByLabelText('Response type *');
    expect(prompt).toBeRequired();
    expect((prompt as HTMLTextAreaElement).labels?.[0]?.querySelector('span')).toHaveClass('text-destructive');
    expect((responseType as HTMLButtonElement).labels?.[0]?.querySelector('span')).toHaveClass('text-destructive');
    expect(responseType).toHaveAttribute('aria-required', 'true');
    expect(screen.getByText('Summary')).not.toHaveTextContent('optional');
    expect(screen.getByText('Overall due date')).not.toHaveTextContent('*');
    expect(screen.getByText('Item due date')).not.toHaveTextContent('*');
  });
});