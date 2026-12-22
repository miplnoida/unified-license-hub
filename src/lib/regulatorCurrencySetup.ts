/**
 * Currency settings, Configuration card: which setup the card is editing.
 * The server lookup falls back to the platform default when a regulator has no
 * setup of its own, so "own" is decided by whose setup came back, never by the
 * presence of a currency.
 */
export const PLATFORM_DEFAULT = 'platform-default';

export type RegulatorCurrencySetup =
  | { kind: 'own'; base: string; reporting: string }
  | { kind: 'missing' }
  | { kind: 'unknown' };

export function regulatorCurrencySetupState(
  scope: string,
  resolved: { regulator_id?: string | null; base_currency?: string | null; reporting_currency?: string | null } | null | undefined,
  unreadable: boolean,
): RegulatorCurrencySetup {
  if (unreadable || !resolved) return { kind: 'unknown' };
  const owner = resolved.regulator_id ?? null;
  const wanted = scope === PLATFORM_DEFAULT ? null : scope;
  if (owner !== wanted) return wanted === null ? { kind: 'unknown' } : { kind: 'missing' };
  return { kind: 'own', base: resolved.base_currency ?? '', reporting: resolved.reporting_currency ?? '' };
}

const CODES: Record<string, string> = {
  FX_FORBIDDEN: 'You are not authorised to change the currency setup.',
  MONETARY_CONFIG_MISSING: 'No currency setup exists for this choice yet.',
};

export function currencySetupErrorMessage(error: unknown, fallback: string): string {
  const raw = String((error as { message?: unknown } | null)?.message ?? '').trim();
  if (!raw) return fallback;
  if (CODES[raw]) return CODES[raw];
  const coded = raw.match(/^[A-Z][A-Z0-9_]+:\s*([\s\S]+)$/);
  if (!coded) return raw;
  const sentence = coded[1].trim();
  return sentence.charAt(0).toUpperCase() + sentence.slice(1) + (/[.!?]$/.test(sentence) ? '' : '.');
}
