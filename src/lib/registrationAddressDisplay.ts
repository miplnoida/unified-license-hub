/** Collapse historical postcode spellings for display only; never rewrite saved answers. */
export function registrationAddressKey(key: string): string {
  return key.replace(/[_\s]/g, '').toLowerCase() === 'postcode' ? 'postcode' : key;
}

export function registrationAddressDisplay(address: Record<string, unknown> | null | undefined): Record<string, unknown> {
  const result: Record<string, unknown> = {};
  for (const [key, value] of Object.entries(address ?? {})) {
    const displayKey = registrationAddressKey(key);
    if (displayKey !== 'postcode' || value != null && value !== '' || !(displayKey in result)) {
      result[displayKey] = value;
    }
  }
  return result;
}