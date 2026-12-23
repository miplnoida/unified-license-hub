import { describe, expect, it } from 'vitest';
import { workAssignmentMessage } from '@/lib/workAssignmentMessages';

describe('My Work assignment refusals are shown in plain words', () => {
  it('tells an officer what they may do without a supervisory right', () => {
    expect(workAssignmentMessage({ message: 'not_authorized: you can pass on your own work; taking or assigning other work needs a supervisory right' }))
      .toMatch(/needs a supervisor/);
  });
  it('asks for a note when work is passed to someone else', () => {
    expect(workAssignmentMessage({ message: 'invalid_input: a note of at least 5 characters is required' })).toMatch(/note of at least 5/);
  });
  it('treats an unknown and an out-of-reach item the same way', () => {
    expect(workAssignmentMessage({ message: 'not_found: this work item is not open or is outside your access' })).toMatch(/no longer open, or it is outside your access/);
  });
  it('never shows a raw server message', () => {
    expect(workAssignmentMessage({ message: 'duplicate key value violates unique constraint "x"' })).not.toMatch(/constraint|duplicate/);
  });
});
