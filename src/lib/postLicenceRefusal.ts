/**
 * Plain-words reason shown beside "Proceed to Application" when the server
 * refuses to create a post-licence request. The server stays the authority;
 * this only labels its refusal code and says what the user can do next.
 */
export interface PostLicenceRefusal { title: string; detail: string }

const KNOWN: Record<string, (licenceNumber?: string | null) => PostLicenceRefusal> = {
  LICENSE_ENTITY_MISMATCH: (n) => ({
    title: 'This licence is not recorded under your institution',
    detail: `The request was not created and nothing was saved. Please ask the regulator to check the institution recorded for licence ${n || 'you selected'}, then try again.`,
  }),
  POST_LICENSE_SERVICE_NOT_APPLICABLE: () => ({
    title: 'This service cannot be requested for a licence yet',
    detail: 'The service is not set up for post-licence or renewal requests, or it is not in effect today. Choose another service, or ask the regulator to review the service set-up.',
  }),
  SERVICE_LICENSE_INCOMPATIBLE: () => ({
    title: 'This service does not apply to the selected licence',
    detail: 'The service belongs to a different regulator, sector or sub-sector than the licence. Choose another service or another licence.',
  }),
  LICENSE_ENTITLEMENT_REQUIRED: () => ({
    title: 'This licence cannot be used for new requests',
    detail: 'Post-licence services are available only for a licence that is issued and in good standing, and only to users authorised for the institution.',
  }),
  LICENSE_NOT_FOUND: () => ({
    title: 'The selected licence could not be found',
    detail: 'Reload the page and select the licence again. If it is still missing, contact the regulator.',
  }),
  APPLICATION_CREATE_FORBIDDEN: () => ({
    title: 'Your account cannot create this request',
    detail: 'Only the institution\u2019s Primary User or an authorised user can file post-licence requests.',
  }),
};

export function postLicenceRefusal(error: unknown, licenceNumber?: string | null): PostLicenceRefusal {
  const message = String((error as any)?.message ?? error ?? '').trim();
  const code = /^([A-Z][A-Z0-9_]{3,}):/.exec(message)?.[1];
  if (code && KNOWN[code]) return KNOWN[code](licenceNumber);
  const text = message.replace(/^[A-Z][A-Z0-9_]{3,}:\s*/, '');
  return {
    title: 'The request could not be created',
    detail: text || 'Nothing was saved. Please try again; if it keeps happening, contact the regulator.',
  };
}
