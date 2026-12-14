# Inline applicant form validation

Removed the aggregated missing-field toast from FormRenderer.reportValidationFailure. Existing individual field/cell messages, Next/Submit refusal and focus remain unchanged. Save/upload error reporting and confirmations are not changed.

Verification: 28 tests passed across tableCellValidation, batch1FormRendererValidation and formPreviewValidation. Updated prior popup assertions to assert visible specific messages and no toast calls, preserving required-field refusals and success checks.

Browser-control check: /tmp/browser/inline-validation/check.py mounted the actual shared renderer with the real Toaster and existing providers, using local in-memory answers only. Next showed separate missing Deposits and Net surplus messages and focused Deposits; no toast or dialog appeared. Submit from another section returned to incomplete cells without a toast. Correcting cells cleared each message and allowed one completion callback. No business records written; no runtime errors. Screenshot inspected.

Not verified: the signed-in applicant's exact application journey (requires an approved existing synthetic applicant session). No publication, emails or backend changes.
