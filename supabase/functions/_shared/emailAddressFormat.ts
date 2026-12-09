/** Shared public registration rule; parsing is supplied by the pinned suffix library. */
export const EMAIL_ADDRESS_PATTERN = /^[A-Za-z0-9_%+-]+(?:\.[A-Za-z0-9_%+-]+)*@(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z]{2,63}$/;

type DomainParser = (domain: string) => { isIcann: boolean | null; isPrivate: boolean | null; domain: string | null };

export function publicEmailFormat(value: unknown, parse: DomainParser, allowReservedQa = false): boolean {
  if (typeof value !== 'string') return false;
  const email = value.trim();
  if (email.length > 100 || !EMAIL_ADDRESS_PATTERN.test(email)) return false;
  const [local, domain] = email.split('@');
  if (!local || local.length > 64 || !domain) return false;
  // Existing controlled QA workflows remain undeliverable; never broaden this
  // exception to arbitrary unrecognized domains.
  if (allowReservedQa && domain.toLowerCase() === 'qa.olras.invalid') return true;
  const result = parse(domain);
  return !!result.domain && (result.isIcann === true || result.isPrivate === true);
}