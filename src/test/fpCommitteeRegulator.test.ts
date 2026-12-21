import { describe, expect, it } from 'vitest';
import { committeeRegulatorProblem, pickCommitteeRegulator } from '@/lib/fp/committeeRegulator';

const A = { id: 'a', name: 'Regulator A' };
const B = { id: 'b', name: 'Regulator B' };

describe('regulator of a new Fit & Proper committee', () => {
  it('ignores a working regulator the creator is not authorised for', () => {
    expect(pickCommitteeRegulator([A], 'zzz')).toBe('a');
    expect(pickCommitteeRegulator([A, B], 'zzz')).toBe('');
  });
  it('uses the working regulator when it is authorised', () => {
    expect(pickCommitteeRegulator([A, B], 'b')).toBe('b');
  });
  it('refuses creation until an authorised regulator is chosen', () => {
    expect(committeeRegulatorProblem([], '')).toMatch(/not authorised/);
    expect(committeeRegulatorProblem([A, B], '')).toMatch(/Choose the regulator/);
    expect(committeeRegulatorProblem([A, B], 'zzz')).toMatch(/Choose the regulator/);
    expect(committeeRegulatorProblem([A, B], 'a')).toBeNull();
  });
});
