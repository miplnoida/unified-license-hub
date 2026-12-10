/**
 * What a service is used for. The server accepts a service for a post-licence
 * or renewal request only when its stage is one of those two
 * (`post_license_service_applicability`); anything else is a new-licence service.
 */
export const SERVICE_STAGE_OPTIONS = [
  { value: 'none', label: 'New licence application' },
  { value: 'post_license', label: 'Post-licence request' },
  { value: 'renewal', label: 'Renewal' },
] as const;

const REQUESTABLE = ['post_license', 'renewal'];

/** Select value for a stored stage; unknown stages are kept so an edit never rewrites them. */
export function serviceStageValue(stored: string | null | undefined): string {
  const v = (stored ?? '').trim();
  return v ? v : 'none';
}

export function serviceStagePayload(value: string): string | null {
  return value === 'none' ? null : value;
}

export function serviceStageLabel(stored: string | null | undefined): string {
  const v = serviceStageValue(stored).toLowerCase();
  return SERVICE_STAGE_OPTIONS.find(o => o.value === v)?.label ?? String(stored);
}

/** Mirrors the server stage rule so the request page never offers a service the server refuses for its stage. */
export function isPostLicenceRequestable(stored: string | null | undefined): boolean {
  return REQUESTABLE.includes((stored ?? '').toLowerCase());
}
