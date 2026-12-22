import { describe, expect, it } from 'vitest';
import { describeExaminationRequestRefusal, examinationRequestState, validateExaminationResponse } from '@/lib/examinationRequests';

describe('institution examination requests', () => {
  it('lets the institution answer only sent or partly received requests', () => {
    expect(examinationRequestState({ status: 'issued' }).canRespond).toBe(true);
    expect(examinationRequestState({ status: 'partially_received' }).canRespond).toBe(true);
    expect(examinationRequestState({ status: 'responded' }).canRespond).toBe(false);
    expect(examinationRequestState({ status: 'received' }).canRespond).toBe(false);
  });
  it('marks an unanswered request overdue only after its due date', () => {
    expect(examinationRequestState({ status: 'issued', due_date: '2026-12-21' }, '2026-12-22').overdue).toBe(true);
    expect(examinationRequestState({ status: 'issued', due_date: '2026-12-22' }, '2026-12-22').overdue).toBe(false);
    expect(examinationRequestState({ status: 'responded', due_date: '2026-12-01' }, '2026-12-22').overdue).toBe(false);
  });
  it('requires a response of at least 10 characters', () => {
    expect(validateExaminationResponse('too short')).toBe('Write a response of at least 10 characters.');
    expect(validateExaminationResponse('Loan tape attached.')).toBeNull();
  });
  it('explains refusals in plain words', () => {
    expect(describeExaminationRequestRefusal('not_authorized: this information request is not addressed to your institution')).toMatch(/not addressed to your institution/);
    expect(describeExaminationRequestRefusal('request_not_open: already answered')).toMatch(/already been answered/);
  });
});
