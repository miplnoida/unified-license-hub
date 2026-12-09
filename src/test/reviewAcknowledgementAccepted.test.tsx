import { describe, it, expect, vi } from 'vitest';
import { render, screen, fireEvent } from '@testing-library/react';
import { ReviewAcknowledgement } from '@/components/applications/ReviewAcknowledgement';

const sections = [{ title: 'Institution details', fields: [{ label: 'Institution name', value: 'Rodney Bay Credit Union' }] }];

describe('applicant declaration on the Review page', () => {
  it('a first visit must tick the declaration before continuing', () => {
    const onAcknowledge = vi.fn();
    render(<ReviewAcknowledgement sections={sections} mode="readonly" onAcknowledge={onAcknowledge} />);
    const proceed = screen.getByRole('button', { name: 'Confirm & Proceed' });
    expect(proceed).toBeDisabled();
    fireEvent.click(screen.getByRole('checkbox'));
    expect(proceed).toBeEnabled();
    fireEvent.click(proceed);
    expect(onAcknowledge).toHaveBeenCalledTimes(1);
  });

  it('an already accepted declaration is shown as accepted and is not asked again', () => {
    const onAcknowledge = vi.fn();
    render(
      <ReviewAcknowledgement
        sections={sections}
        mode="readonly"
        onAcknowledge={onAcknowledge}
        acknowledged
        acknowledgedAt="2026-12-08T15:00:00.000Z"
        proceedLabel="Continue to Submit"
      />,
    );
    const box = screen.getByRole('checkbox');
    expect(box).toBeChecked();
    expect(box).toBeDisabled();
    expect(screen.getByTestId('declaration-accepted')).toHaveTextContent('already accepted');
    expect(screen.queryByText('Please acknowledge the declaration to proceed.')).toBeNull();
    const proceed = screen.getByRole('button', { name: 'Continue to Submit' });
    expect(proceed).toBeEnabled();
    fireEvent.click(proceed);
    expect(onAcknowledge).toHaveBeenCalledTimes(1);
  });
});
