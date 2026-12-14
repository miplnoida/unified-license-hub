import { describe, expect, it } from 'vitest';
import { isPersonNameField, personNameError, PERSON_NAME_MESSAGE } from '@/lib/personName';

const officer = { type: 'text', label: 'Name of authorised officer', fieldName: 'name_of_authorised_officer' };

describe('person name answers', () => {
  it('refuses label-like text in the authorised officer name', () => {
    expect(personNameError(officer, 'Art name: ---Name of authorised officer')).toBe(PERSON_NAME_MESSAGE);
    expect(personNameError(officer, 'Arti: Manager')).toBe(PERSON_NAME_MESSAGE);
    expect(personNameError(officer, 'John 123')).toBe(PERSON_NAME_MESSAGE);
    expect(personNameError(officer, 'J')).toBe(PERSON_NAME_MESSAGE);
  });
  it('accepts real names', () => {
    for (const name of ['Arti Sharma', "Mary-Anne O'Neil", 'Dr. José St. Clair', 'A. K. Singh Jr.', '  Arti   Sharma '])
      expect(personNameError(officer, name)).toBeNull();
    expect(personNameError(officer, '')).toBeNull();
  });
  it('applies to people only, not company or other names', () => {
    for (const label of ['Authorised Officer Name', 'Authorised Signatory Name', 'Director Full Name', 'Nominated Officer / MLRO Name', 'Beneficial Owner Full Name'])
      expect(isPersonNameField({ type: 'text', label })).toBe(true);
    for (const label of ['Legal Business Name', 'Branch Name', 'Shareholder Name', 'Service Provider Name', 'Name of Pension Plan / Fund', 'Position', 'Senior Officers List', 'Name Reservation Reference'])
      expect(isPersonNameField({ type: 'text', label })).toBe(false);
    expect(isPersonNameField({ type: 'textarea', label: 'Name of authorised officer' })).toBe(false);
    expect(personNameError({ type: 'text', label: 'Legal Business Name' }, 'ABC 123 Ltd: Co')).toBeNull();
  });
});
