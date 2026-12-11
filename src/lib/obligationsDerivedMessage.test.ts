import { describe, expect, it } from 'vitest';
import { obligationsDerivedMessage } from './obligationsDerivedMessage';

describe('obligationsDerivedMessage', () => {
  it('reports exact created and closed counts', () => {
    expect(obligationsDerivedMessage({ created: 3, closed: 1 })).toBe('Obligations updated: 3 created, 1 closed');
    expect(obligationsDerivedMessage({ created: 0, closed: 2, reason: null })).toBe('Obligations updated: 0 created, 2 closed');
  });
  it('gives the server reason when nothing changed', () => {
    expect(obligationsDerivedMessage({ created: 0, closed: 0, reason: 'every applicable obligation already exists' }))
      .toBe('No obligations changed: every applicable obligation already exists');
  });
  it('never claims an update when nothing changed and no reason came back', () => {
    expect(obligationsDerivedMessage({ created: 0, closed: 0 })).toBe('No obligations changed: nothing needed to change');
    expect(obligationsDerivedMessage(null)).toBe('No obligations changed: nothing needed to change');
  });
});
