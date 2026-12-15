# src/components/applications
- Submission receipt Download generates a PDF via `submissionReceiptPdf` or saves the existing authorized PDF via `saveBlobAs`; never call Print/open a tab from Download, so keeping a receipt needs one click and does not alter official artifacts.
- Review tables (`ReviewAcknowledgement`) render only the question's configured columns in configured order; the row-change marker column appears only when a row differs from the baseline and is never labelled as a question column — so review, preview and entry always show the same headers.
