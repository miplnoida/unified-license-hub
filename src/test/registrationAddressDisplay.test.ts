import { describe, expect, it } from 'vitest';
import { registrationAddressDisplay, registrationAddressKey } from '@/lib/registrationAddressDisplay';

describe('registration address display', () => {
  it.each(['mailing', 'physical'])('merges %s legacy and dynamic postcode answers into one entry without changing the originals', () => {
    const saved = { street: 'Main Street', postCode: '12345' };
    const answers = { postcode: '12345', city: 'Castries' };
    const display = registrationAddressDisplay(saved);
    for (const [key, value] of Object.entries(answers)) display[registrationAddressKey(key)] = value;
    expect(display).toEqual({ street: 'Main Street', postcode: '12345', city: 'Castries' });
    expect(saved).toEqual({ street: 'Main Street', postCode: '12345' });
  });

  it('retains a populated legacy postcode when another spelling is empty', () => {
    expect(registrationAddressDisplay({ postCode: '12345', postcode: '' })).toEqual({ postcode: '12345' });
  });

  it('collapses capitalized and underscore aliases without merging other address fields', () => {
    expect(registrationAddressDisplay({ PostCode: '12345', post_code: '12345', addressLine1: 'Main Street', address_line2: 'Unit 2' }))
      .toEqual({ postcode: '12345', addressLine1: 'Main Street', address_line2: 'Unit 2' });
  });

  it('handles absent addresses', () => {
    expect(registrationAddressDisplay(null)).toEqual({});
  });
});