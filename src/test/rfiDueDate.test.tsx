import { describe, expect, it, vi, beforeEach, afterEach } from 'vitest';
import { render, screen, fireEvent, waitFor } from '@testing-library/react';
import { rfiDueDateError, RFI_DUE_DATE_PAST_MESSAGE } from '@/lib/rfiDueDate';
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