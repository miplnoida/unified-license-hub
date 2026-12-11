import { useState } from 'react';
import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { afterEach, describe, expect, it } from 'vitest';
import { CountryTelephoneInput } from '@/components/registration/CountryTelephoneInput';
import { Button } from '@/components/ui/button';
import { phoneError, resolvePhoneCountry } from '@/lib/registrationCredentials';

afterEach(cleanup);

function TelephoneStep({ country }: { country?: string }) {
  const [value, setValue] = useState('');
  const [error, setError] = useState<string | null>(null);
  return <>
    <CountryTelephoneInput label="Telephone" country={country} value={value}
      onChange={next => { setValue(next); setError(null); }}
      onCountryChange={() => undefined} onBlur={() => undefined} invalid={!!error} />
    {error && <p role="alert">{error}</p>}
    <Button onClick={() => {
      const selected = resolvePhoneCountry(country, value);
      setError(selected ? phoneError(value, selected) : 'Select the telephone country');
    }}>Next</Button>
  </>;
}

describe('telephone validation feedback', () => {
  it.each([undefined, 'LC'])('keeps a single error before and after Next (country %s)', country => {
    render(<TelephoneStep country={country} />);
    fireEvent.change(screen.getByRole('textbox', { name: 'Telephone' }), { target: { value: '123' } });
    expect(screen.getAllByRole('alert')).toHaveLength(1);
    fireEvent.click(screen.getByRole('button', { name: 'Next' }));
    expect(screen.getAllByRole('alert')).toHaveLength(1);
    fireEvent.click(screen.getByRole('button', { name: 'Next' }));
    expect(screen.getAllByRole('alert')).toHaveLength(1);
  });

  it('restores immediate feedback after editing clears the parent error', () => {
    render(<TelephoneStep country="LC" />);
    const input = screen.getByRole('textbox', { name: 'Telephone' });
    fireEvent.change(input, { target: { value: '123' } });
    fireEvent.click(screen.getByRole('button', { name: 'Next' }));
    fireEvent.change(input, { target: { value: '12' } });
    expect(screen.getAllByRole('alert')).toHaveLength(1);
    fireEvent.change(input, { target: { value: '' } });
    expect(screen.queryAllByRole('alert')).toHaveLength(0);
  });
});