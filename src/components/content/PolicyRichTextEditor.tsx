import { lazy, Suspense } from 'react';
import { PolicyBasicEditor, type PolicyEditorProps } from '@/components/content/PolicyBasicEditor';
import { CKEDITOR_LICENSE_KEY, ckeditorLicensed } from '@/lib/ckeditorLicense';

const PolicyCkEditor = lazy(() => import('@/components/content/PolicyCkEditor'));

/**
 * Formatted-text editor for the managed public pages, using CKEditor 5's
 * free GPL edition. The basic editor remains available as a fallback.
 */
export function PolicyRichTextEditor(props: PolicyEditorProps) {
  if (!ckeditorLicensed()) return <PolicyBasicEditor {...props} />;
  return (
    <Suspense fallback={<div className="h-[380px] rounded-md border bg-muted/30" aria-busy="true" />}>
      <PolicyCkEditor {...props} licenseKey={CKEDITOR_LICENSE_KEY} />
    </Suspense>
  );
}
