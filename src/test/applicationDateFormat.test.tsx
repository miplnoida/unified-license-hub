import { describe, expect, it } from 'vitest';
import { fireEvent, render, screen } from '@testing-library/react';
import { useState } from 'react';
import { Input } from '@/components/ui/input';
import { formatDateOnly, formatDateTime } from '@/lib/datetime';

describe('application calendar dates', () => {
  it('keeps date-only values unchanged across entry and review', () => {
    expect(formatDateOnly('2021-02-27')).toBe('2021-02-27');
    expect(formatDateOnly('2025-06-05')).toBe('2025-06-05');
  });
  it('accepts leap dates and refuses impossible dates', () => {
    expect(formatDateOnly('2024-02-29')).toBe('2024-02-29');
    expect(formatDateOnly('2025-02-29')).toBe('—');
    expect(formatDateOnly('2026-13-01')).toBe('—');
  });
  it('preserves local event time alongside yyyy-mm-dd', () => {
    expect(formatDateTime(new Date(2026, 11, 11, 14, 5))).toBe('2026-12-11, 02:05 pm');
  });
  it('preserves native constraints and the selected value through review', () => {
    function Journey() {
      const [value, setValue] = useState('2021-02-27');
      return <><Input aria-label="Start date" type="date" min="2020-01-01" max="2026-12-31" required value={value} onChange={e => setValue(e.target.value)} /><output aria-label="Review date">{formatDateOnly(value)}</output></>;
    }
    render(<Journey />);
    const input = screen.getByLabelText('Start date') as HTMLInputElement;
    fireEvent.change(input, { target: { value: '2025-06-05' } });
    expect(input.value).toBe('2025-06-05');
    expect(screen.getByLabelText('Review date').textContent).toBe('2025-06-05');
    expect(input.min).toBe('2020-01-01');
    expect(input.max).toBe('2026-12-31');
    expect(input.required).toBe(true);
  });
});