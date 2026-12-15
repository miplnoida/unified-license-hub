import jsPDF from 'jspdf';
import { saveBlobAs } from '@/lib/accessCheckedFile';

export interface SubmissionReceiptDetails {
  title: string;
  message: string;
  referenceNumber: string;
  submittedLabel: string;
  status?: string | null;
  nextStep?: string | null;
}

/** A copy of the displayed receipt, not a new official decision or artifact. */
export function createSubmissionReceiptPdf(details: SubmissionReceiptDetails): Blob {
  const doc = new jsPDF({ unit: 'mm', format: 'a4' });
  doc.setProperties({ title: details.title, subject: 'Submission receipt' });
  const margin = 20;
  const width = doc.internal.pageSize.getWidth() - margin * 2;
  const bottom = doc.internal.pageSize.getHeight() - margin;
  let y = margin;
  const text = (value: string, size = 11, bold = false) => {
    doc.setFont('helvetica', bold ? 'bold' : 'normal');
    doc.setFontSize(size);
    const lineHeight = size * 0.48;
    for (const line of doc.splitTextToSize(value, width) as string[]) {
      if (y + lineHeight > bottom) { doc.addPage(); y = margin; }
      doc.text(line, margin, y);
      y += lineHeight;
    }
    y += 4;
  };
  text(details.title, 18, true);
  text(details.message);
  const field = (label: string, value: string) => {
    if (y + 25 > bottom) { doc.addPage(); y = margin; }
    text(label, 10, true);
    text(value);
  };
  field('Reference', details.referenceNumber);
  field('Submitted', details.submittedLabel);
  if (details.status) field('Current Status', details.status);
  if (details.nextStep) field('Expected Next Step', details.nextStep);
  return doc.output('blob');
}

export function downloadSubmissionReceipt(details: SubmissionReceiptDetails): void {
  const reference = details.referenceNumber.replace(/[^a-zA-Z0-9_-]/g, '_') || 'submission';
  saveBlobAs(createSubmissionReceiptPdf(details), `submission-${reference}.pdf`);
}