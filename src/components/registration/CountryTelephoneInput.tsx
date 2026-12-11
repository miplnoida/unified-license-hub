import { Input } from '@/components/ui/input';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { PHONE_COUNTRIES, phoneError, phonePlaceholder, resolvePhoneCountry, sanitizePhoneInput } from '@/lib/registrationCredentials';

interface Props {
  value: string;
  country: unknown;
  onChange: (value: string) => void;
  onCountryChange: (country: string) => void;
  onBlur: (value: string) => void;
  disabled?: boolean;
  invalid?: boolean;
  label: string;
  maxLength?: number;
}

export function CountryTelephoneInput({ value, country, onChange, onCountryChange, onBlur, disabled, invalid, label, maxLength = 20 }: Props) {
  const selected = resolvePhoneCountry(country, value);
  const issue = value ? (selected ? phoneError(value, selected) : 'Select the telephone country') : null;
  return (
    <div className="space-y-1.5">
      <div className="grid grid-cols-1 gap-2 sm:grid-cols-[minmax(0,15rem)_minmax(0,1fr)]">
        <Select value={selected || 'none'} disabled={disabled} onValueChange={code => {
          onCountryChange(code);
          // Keep the entered number: changing country must not silently alter it.
          onChange(value);
        }}>
          <SelectTrigger aria-label={`${label} country`} className={invalid || issue ? 'border-destructive' : ''}>
            <SelectValue placeholder="Select country" />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="none" disabled>Select country</SelectItem>
            {PHONE_COUNTRIES.map(c => <SelectItem key={c.code} value={c.code}>{c.name} (+{c.callingCode})</SelectItem>)}
          </SelectContent>
        </Select>
        <Input aria-label={label} type="tel" inputMode="tel" maxLength={maxLength} value={value}
          onChange={e => onChange(sanitizePhoneInput(e.target.value, selected))}
          onBlur={e => onBlur(e.target.value)} placeholder={phonePlaceholder(selected)} disabled={disabled}
          className={invalid || issue ? 'border-destructive' : ''} />
      </div>
      {/* Parent forms render their validation error once Next has been attempted. */}
      {!invalid && issue && <p className="text-sm text-destructive" role="alert">{issue}</p>}
    </div>
  );
}