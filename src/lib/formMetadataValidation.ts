import { z } from 'zod';

const selection = (label: string) => z.string().trim().min(1, `Please select a ${label}.`).refine(value => value !== 'none', `Please select a ${label}.`);
const taxonomySchema = z.object({
  sector_id: selection('sector'),
  sub_sector_id: selection('sub-sector'),
  category_id: selection('category'),
});
const nameSchema = z.object({ name: z.string().trim().min(1, 'Please enter a form name.') });
export type FormMetadataErrors = Partial<Record<'name' | 'sector_id' | 'sub_sector_id' | 'category_id', string>>;
export type FormMetadata = {
  form_type: string;
  name?: string;
  sector_id?: string | null;
  sub_sector_id?: string | null;
  category_id?: string | null;
};

// Every application-template type, including the legacy internal alias, must
// select all three; service remains optional. Registration settings use their
// separate designer and do not call this application-template save guard.
export function formMetadataErrors(metadata: FormMetadata, checkName = true): FormMetadataErrors {
  const errors: FormMetadataErrors = {};
  const results = [];
  results.push(taxonomySchema.safeParse({
    sector_id: metadata.sector_id ?? '',
    sub_sector_id: metadata.sub_sector_id ?? '',
    category_id: metadata.category_id ?? '',
  }));
  if (checkName) results.push(nameSchema.safeParse({ name: metadata.name ?? '' }));
  for (const result of results) {
    if (!result.success) for (const issue of result.error.issues) {
      errors[issue.path[0] as keyof FormMetadataErrors] = issue.message;
    }
  }
  return errors;
}

export function requireFormMetadata(metadata: FormMetadata): void {
  const error = Object.values(formMetadataErrors(metadata))[0];
  if (error) throw new Error(error);
}