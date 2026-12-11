# Shared controls

- Supporting-document queues use `supportingDocumentDuplicates.ts` before staging and upload, with caller-readable application/form/current-version filenames; intentional Replace stays separate — so repeated filenames warn consistently without blocking legitimate document updates or changing history.
- Supporting-document Replace, registration and Document Store use `refuseSameDocumentReplacement` before upload — so normalized matching filenames warn without changing the attachment.