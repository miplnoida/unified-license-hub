import { lazy, Suspense } from 'react';
import { PolicyBasicEditor, type PolicyEditorProps } from '@/components/content/PolicyBasicEditor';
import { CKEDITOR_LICENSE_KEY, ckeditorLicensed } from '@/lib/ckeditorLicense';

const PolicyCkEditor = lazy(() => import('@/components/content/PolicyCkEditor'));

/**
 * Formatted-text editor for the managed public pages: CKEditor 5 once the
 * organisation's licence key is set, the built-in editor until then.
 */
export function PolicyRichTextEditor(props: PolicyEditorProps) {
  if (!ckeditorLicensed()) return <PolicyBasicEditor {...props} />;
  return (
    <Suspense fallback={<div className="h-[380px] rounded-md border bg-muted/30" aria-busy="true" />}>
      <PolicyCkEditor {...props} licenseKey={CKEDITOR_LICENSE_KEY} />
    </Suspense>
  );
}
