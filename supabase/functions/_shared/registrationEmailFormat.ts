import { parse } from 'npm:tldts@7.6.6';
import { publicEmailFormat } from './emailAddressFormat.ts';

export function validRegistrationEmail(value: unknown): boolean {
  return publicEmailFormat(value, domain => parse(domain, { allowPrivateDomains: true }), true);
}