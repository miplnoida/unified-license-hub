import { describe, expect, it, vi } from 'vitest';
import { fireEvent, render, screen } from '@testing-library/react';
import { Input } from '@/components/ui/input';
import { blockSignKeys, numberPlusRefused } from '@/lib/numberSign';

describe('shared number input plus refusal', () => {
  it('refuses plus and numpad Add even without a renderer handler', () => {
    const handler = vi.fn();
    render(<Input type="number" aria-label="Members" onKeyDown={handler} />);
    const input = screen.getByRole('spinbutton', { name: 'Members' });
    expect(fireEvent.keyDown(input, { key: '+' })).toBe(false);
    expect(fireEvent.keyDown(input, { key: 'Add' })).toBe(false);
    expect(handler).not.toHaveBeenCalled();
    expect(fireEvent.keyDown(input, { key: '5' })).toBe(true);
    expect(handler).toHaveBeenCalledOnce();
  });
  it('refuses signed paste and drag while allowing ordinary numbers', () => {
    render(<Input type="number" aria-label="Members" />);
    const input = screen.getByRole('spinbutton', { name: 'Members' });
    for (const text of ['+25', '++', '1e+3', '25+']) {
      expect(fireEvent.paste(input, { clipboardData: { getData: () => text } })).toBe(false);
      expect(fireEvent.drop(input, { dataTransfer: { getData: () => text } })).toBe(false);
    }
    expect(fireEvent.paste(input, { clipboardData: { getData: () => '25' } })).toBe(true);
  });
  it('retains renderer-specific negative rules and ordinary editing', () => {
    render(<><Input type="number" aria-label="Count" onKeyDown={blockSignKeys(false)} /><Input type="number" aria-label="Profit" onKeyDown={blockSignKeys(true)} /></>);
    expect(fireEvent.keyDown(screen.getByLabelText('Count'), { key: '-' })).toBe(false);
    expect(fireEvent.keyDown(screen.getByLabelText('Profit'), { key: '-' })).toBe(true);
    expect(fireEvent.keyDown(screen.getByLabelText('Count'), { key: 'Backspace' })).toBe(true);
  });
  it('does not restrict plus in phone or text fields', () => {
    render(<><Input type="tel" aria-label="Phone" /><Input aria-label="Description" /></>);
    for (const name of ['Phone', 'Description']) {
      expect(fireEvent.keyDown(screen.getByLabelText(name), { key: '+' })).toBe(true);
      expect(fireEvent.paste(screen.getByLabelText(name), { clipboardData: { getData: () => '+1' } })).toBe(true);
    }
  });
  it('also protects decimal and numeric text controls', () => {
    render(<><Input inputMode="decimal" aria-label="Amount" /><Input inputMode="numeric" aria-label="Precision" /></>);
    for (const name of ['Amount', 'Precision']) {
      expect(fireEvent.keyDown(screen.getByLabelText(name), { key: '+' })).toBe(false);
      expect(fireEvent.paste(screen.getByLabelText(name), { clipboardData: { getData: () => '+1' } })).toBe(false);
    }
  });
  it('identifies plus in mobile insertion data without rejecting decimals or negatives', () => {
    expect(numberPlusRefused('+')).toBe(true);
    expect(numberPlusRefused('1e+3')).toBe(true);
    expect(numberPlusRefused('-12.50')).toBe(false);
    expect(numberPlusRefused(null)).toBe(false);
  });
});