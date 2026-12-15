/**
 * The organisation's CKEditor 5 commercial licence key. CKEditor reads it in
 * the browser, so it is a publishable, domain-bound key, not a secret.
 * While it is empty the Content Management editor stays on the built-in
 * editor: CKEditor is never run without the organisation's own licence.
 */
export const CKEDITOR_LICENSE_KEY = '';

export function ckeditorLicensed(key: string = CKEDITOR_LICENSE_KEY): boolean {
  const k = key.trim();
  // 'GPL' is the open-source licence, which the organisation did not choose.
  return k !== '' && k.toUpperCase() !== 'GPL';
}
