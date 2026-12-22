import { describe, expect, it } from 'vitest';
import { needsPeriodChoice, periodChoiceLabel } from '@/lib/returns/filingStatusLabels';

describe('New Return period choice', () => {
  it('asks for a period whenever the year holds more than one, for any frequency', () => {
    expect(needsPeriodChoice(3)).toBe(true);
    expect(needsPeriodChoice(1)).toBe(false);
    expect(needsPeriodChoice(0)).toBe(false);
  });
  it('names a quarterly period by its quarter and a monthly period by its label', () => {
    expect(periodChoiceLabel('QUARTERLY', { period_start: '2026-10-01', period_label: '2026-Q4' })).toBe('Q4 — 2026-Q4');
    expect(periodChoiceLabel('MONTHLY', { period_start: '2026-11-01', period_label: '2026-11' })).toBe('2026-11');
  });
});
