export interface RegistrationPpocDetails {
  firstName: string;
  lastName: string;
  email: string;
  telephone: string;
  registrationReference: string;
}

type RegistrationRecord = Record<string, unknown>;

function record(value: unknown): RegistrationRecord {
  return value && typeof value === 'object' && !Array.isArray(value)
    ? value as RegistrationRecord
    : {};
}

function text(value: unknown): string {
  return typeof value === 'string' ? value.trim() : '';
}

/**
 * Selects only the public contact fields captured by applicant registration.
 * The allow-list deliberately excludes credentials, documents and every other
 * saved form answer. Top-level registration columns are the canonical values;
 * entity_specific_data supports older rows that only retained the form answer.
 */
export function registrationPpocDetails(value: unknown): RegistrationPpocDetails | null {
  if (!value || typeof value !== 'object' || Array.isArray(value)) return null;

  const registration = record(value);
  const savedAnswers = record(registration.entity_specific_data);

  return {
    firstName: text(registration.first_name) || text(savedAnswers.first_name),
    lastName: text(registration.last_name) || text(savedAnswers.last_name),
    email: text(registration.email) || text(savedAnswers.email),
    telephone: text(registration.telephone) || text(savedAnswers.telephone),
    registrationReference: text(registration.registration_reference),
  };
}
