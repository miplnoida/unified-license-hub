import { describe, expect, it } from 'vitest';
import { findIncreases, tightened } from '../../scripts/lint-baseline.mjs';

// Approved lint baseline: no new violations, and the baseline can only shrink.
describe('lint baseline', () => {
  const baseline = { 'a.ts|rule|error': 3, 'b.ts|rule|warning': 1 };
  it('accepts the recorded violations and fewer', () => {
    expect(findIncreases(baseline, { 'a.ts|rule|error': 3 })).toEqual([]);
    expect(findIncreases(baseline, { 'a.ts|rule|error': 1 })).toEqual([]);
  });
  it('rejects one more violation in a recorded file', () => {
    expect(findIncreases(baseline, { 'a.ts|rule|error': 4 })).toEqual([{ key: 'a.ts|rule|error', allowed: 3, found: 4 }]);
  });
  it('rejects any violation in a file or rule that is not recorded', () => {
    expect(findIncreases(baseline, { 'new.ts|rule|error': 1 })).toHaveLength(1);
    expect(findIncreases(baseline, { 'a.ts|other-rule|error': 1 })).toHaveLength(1);
  });
  it('tightening only lowers or removes entries, never adds or raises one', () => {
    expect(tightened(baseline, { 'a.ts|rule|error': 9, 'new.ts|rule|error': 5 })).toEqual({ 'a.ts|rule|error': 3 });
    expect(tightened(baseline, { 'a.ts|rule|error': 2, 'b.ts|rule|warning': 1 })).toEqual({ 'a.ts|rule|error': 2, 'b.ts|rule|warning': 1 });
  });
});
