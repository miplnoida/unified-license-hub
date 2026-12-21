/**
 * The forms an application holds: the stored form list plus any form the
 * application already has a pinned version for. A draft created before its
 * form was published keeps an empty list but gains a pinned version once the
 * applicant fills the form, so both sources must count.
 */
export function applicationFormTemplateIds(data: unknown): string[] {
  const d = (data ?? {}) as { form_template_ids?: unknown; form_version_ids?: unknown };
  const listed = Array.isArray(d.form_template_ids)
    ? d.form_template_ids.filter((v): v is string => typeof v === 'string' && v.length > 0)
    : [];
  const pinned = d.form_version_ids && typeof d.form_version_ids === 'object' && !Array.isArray(d.form_version_ids)
    ? Object.entries(d.form_version_ids as Record<string, unknown>)
        .filter(([, version]) => typeof version === 'string' && version.length > 0)
        .map(([templateId]) => templateId)
    : [];
  return Array.from(new Set([...listed, ...pinned]));
}
