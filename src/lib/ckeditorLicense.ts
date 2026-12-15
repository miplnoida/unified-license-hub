/**
 * CKEditor 5's free, self-hosted GPL edition needs this literal licence key,
 * not a commercial key or a secret. The owner chose this edition on 2026-12-15.
 */
export const CKEDITOR_LICENSE_KEY = 'GPL';

export function ckeditorLicensed(key: string = CKEDITOR_LICENSE_KEY): boolean {
  return key.trim() !== '';
}
