import { getCountries, getCountryCallingCode, parsePhoneNumberFromString, validatePhoneNumberLength, type CountryCode } from 'libphonenumber-js/max';
import examples from 'libphonenumber-js/mobile/examples';
import metadata from 'libphonenumber-js/metadata.max.json';

/** Shared registration telephone and password rules. */
export const PHONE_MAX_DIGITS = 15;
export const PHONE_MIN_DIGITS = 7;

const countryNames = new Intl.DisplayNames(['en'], { type: 'region' });
export const PHONE_COUNTRIES = getCountries().map(code => ({ code, name: countryNames.of(code) || code, callingCode: getCountryCallingCode(code) })).sort((a, b) => a.name.localeCompare(b.name));
export const phoneCountryKey = (fieldName: string) => `${fieldName}__phone_country`;

export function resolvePhoneCountry(selected: unknown, value: unknown): CountryCode | undefined {
  if (typeof selected === 'string' && getCountries().includes(selected as CountryCode)) return selected as CountryCode;
  const text = String(value ?? '').trim();
  return text.startsWith('+') ? parsePhoneNumberFromString(text)?.country : undefined;
}

export function phonePlaceholder(country?: CountryCode): string {
  if (!country) return '+country code telephone number';
  return parsePhoneNumberFromString(examples[country], country)?.formatInternational() || `+${getCountryCallingCode(country)}`;
}

function nationalLengths(country: CountryCode): number[] {
  // Standard fixed/mobile contact numbers, not premium/service short codes.
  const plan: unknown[] = metadata.countries[country];
  const general = Array.isArray(plan[3]) ? plan[3] as number[] : [PHONE_MAX_DIGITS];
  const types = Array.isArray(plan[11]) ? plan[11] : [];
  const lengths = [...new Set(types.slice(0, 2).flatMap(type => Array.isArray(type)
    ? (Array.isArray(type[1]) ? type[1] as number[] : general) : []))];
  return lengths.length ? lengths : general;
}

/** Drops anything that cannot be part of a telephone number as it is typed. */
export function sanitizePhoneInput(raw: string, country?: CountryCode): string {
  const international = raw.trim().startsWith('+');
  const parsed = country ? parsePhoneNumberFromString(raw, country) : undefined;
  const trunk = !international && raw.trim().startsWith('0') && parsed && parsed.nationalNumber.length < raw.replace(/\D/g, '').length ? 1 : 0;
  const maxDigits = country
    ? Math.min(PHONE_MAX_DIGITS, Math.max(...nationalLengths(country)) + (international ? getCountryCallingCode(country).length : trunk))
    : PHONE_MAX_DIGITS;
  let out = '';
  let digits = 0;
  for (const ch of String(raw ?? '')) {
    if (ch >= '0' && ch <= '9') {
      if (digits >= maxDigits) continue;
      digits += 1;
      out += ch;
    } else if (ch === '+') {
      if (out.length === 0) out += ch;
    } else if (ch === ' ' || ch === '-' || ch === '(' || ch === ')') {
      out += ch;
    }
  }
  return out;
}

/** Error text for a telephone number, or null. An empty value is not judged here. */
export function phoneError(value: unknown, country?: CountryCode): string | null {
  const text = String(value ?? '').trim();
  if (!text) return null;
  if (!/^\+?[\d\s\-()]+$/.test(text)) return 'Telephone may contain only digits, spaces, hyphens, brackets and a leading +';
  const digits = text.replace(/\D/g, '');
  if (country) {
    const name = countryNames.of(country) || country;
    if (text.startsWith('+') && !text.startsWith(`+${getCountryCallingCode(country)}`)) return `Use the +${getCountryCallingCode(country)} country code for ${name}`;
    const length = validatePhoneNumberLength(text, country);
    if (length) return `Enter a telephone number with a valid length for ${name}`;
    const parsed = parsePhoneNumberFromString(text, country);
    if (!parsed || !nationalLengths(country).includes(parsed.nationalNumber.length)) return `Enter a telephone number with a valid length for ${name}`;
    if (parsed?.country && parsed.country !== country) return `Enter a telephone number for ${name}`;
    return null;
  }
  if (text.startsWith('+1')) {
    return digits.length === 11 ? null : 'A +1 telephone number must have 10 digits after the country code';
  }
  if (digits.length < PHONE_MIN_DIGITS) return `Telephone must have at least ${PHONE_MIN_DIGITS} digits`;
  if (digits.length > PHONE_MAX_DIGITS) return `Telephone must have at most ${PHONE_MAX_DIGITS} digits`;
  return null;
}

export const PASSWORD_RULES = [
  { label: 'At least 8 characters', test: (p: string) => p.length >= 8 },
  { label: 'Uppercase letter', test: (p: string) => /[A-Z]/.test(p) },
  { label: 'Lowercase letter', test: (p: string) => /[a-z]/.test(p) },
  { label: 'Number', test: (p: string) => /\d/.test(p) },
  { label: 'Special character (!@#$...)', test: (p: string) => /[!@#$%^&*()_+\-=[\]{};':"\\|,.<>/?]/.test(p) },
];

/** Error text for a new password that misses a rule, or null. An empty value is not judged here. */
export function passwordError(value: unknown): string | null {
  const text = String(value ?? '');
  if (!text) return null;
  if (PASSWORD_RULES.every((r) => r.test(text))) return null;
  return 'Password must have at least 8 characters, with an uppercase letter, a lowercase letter, a number and a special character';
}
