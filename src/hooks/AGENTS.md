# src/hooks

- Correspondence delivery-evidence wording is decided only by `deliveryEvidenceView` (`useCorrespondenceQueue.ts`); an item with `direction = 'inbound'` is never described with outbound delivery states — so a received message cannot be shown as sent or unconfirmed.
