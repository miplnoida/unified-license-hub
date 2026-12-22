/** Display rules for an institution's examination information requests. The server decides who may answer. */
export interface ExaminationRequestRow { status: string; due_date?: string | null }

export function examinationRequestState(r: ExaminationRequestRow, today: string = new Date().toISOString().slice(0, 10)) {
  const canRespond = r.status === 'issued' || r.status === 'partially_received';
  const overdue = canRespond && !!r.due_date && r.due_date < today;
  const label = r.status === 'received' ? 'Accepted by the regulator'
    : r.status === 'responded' ? 'Sent – being checked'
    : r.status === 'partially_received' ? (overdue ? 'More needed – overdue' : 'More needed')
    : overdue ? 'Overdue' : 'Waiting for your response';
  return { canRespond, overdue, label };
}

export function validateExaminationResponse(text: string): string | null {
  return text.trim().length < 10 ? 'Write a response of at least 10 characters.' : null;
}

export function describeExaminationRequestRefusal(raw?: string | null): string {
  const m = (raw ?? '').trim();
  if (/response_required/.test(m)) return 'Write a response of at least 10 characters.';
  if (/request_not_open/.test(m)) return 'This request has already been answered or the examination is closed. Refresh the page to see its latest status.';
  if (/not_authori[sz]ed/.test(m)) return 'This request is not addressed to your institution, or you are not allowed to answer for it.';
  return m || 'Your response could not be sent. Please try again.';
}
