# src/hooks

- Profile and Settings notification preferences use `useNotificationPreferenceAccess` (loaded internal audience plus `notification_management.view`); both the tab and preference content are gated — so external applicants cannot mount the staff catalogue and delivery remains unchanged.

- Correspondence delivery-evidence wording is decided only by `deliveryEvidenceView` (`useCorrespondenceQueue.ts`); an item with `direction = 'inbound'` is never described with outbound delivery states — so a received message cannot be shown as sent or unconfirmed.
- Every correspondence mutation invalidates the keys from `correspondenceMutationKeys` (`useCorrespondence.ts`) — so the conversation, case header, delivery evidence and staff queue never disagree after a reply or dispatch; a new correspondence query key is added there.
- Unlicensed applicants receive only entity-facing threads linked by `source_id` to their own applications; both correspondence read models and row security share `correspondence_thread_visible`, and `source_reference` alone never grants access — so typed references and institution-wide threads cannot expose communication.

- Applicant action state is fetched in batches by `useApplicationActionStates`, refreshed on focus and invalidated after payment/submission; commands revalidate transactionally — so a cached action never authorises a stale-tab write.
- The application Documents tab reads only supporting uploads through `useApplicationDocuments`: form-bound document groups, their general `file_uploads` counterparts (including `form-management` paths), `form_field` uploads and file references in form answers stay in their form fields — so one attachment is not presented as two different kinds of evidence.

- A new Fit & Proper committee's regulator comes only from `useFpCommitteeRegulator` (server list `fp_my_regulators`, default via `pickCommitteeRegulator`), never straight from the header's working regulator — so a committee is never created for, or refused because of, a regulator the creator is not authorised for.
