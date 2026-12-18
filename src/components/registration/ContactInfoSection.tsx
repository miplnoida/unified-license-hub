import { Input } from '@/components/ui/input';
import { personNameInputAllowed } from '@/lib/personName';
import { CountryTelephoneInput } from './CountryTelephoneInput';
import { Label } from '@/components/ui/label';
import { isValidEmailFormat } from '@/lib/registrationFieldLimits';

interface Props {
  firstName: string;
  lastName: string;
  telephone: string;
  telephoneCountry?: string;
  email: string;
  onChange: (field: string, value: string) => void;
  errors: Record<string, string>;
}

export function ContactInfoSection({ firstName, lastName, telephone, telephoneCountry, email, onChange, errors }: Props) {
  const emailError = errors.email || (email && !isValidEmailFormat(email) ? 'Enter a valid email address, for example name@example.com' : undefined);
  return (
    <div className="form-section">
      <h3 className="text-lg font-semibold text-foreground">Principal Point of Contact Information</h3>
      <p className="text-sm text-muted-foreground">Details of the primary contact person for this application.</p>

      <div className="grid md:grid-cols-2 gap-6 pt-2">
        <div className="space-y-2">
          <Label htmlFor="firstName">First Name <span className="text-destructive ml-0.5" aria-hidden="true">*</span></Label>
          <Input
            id="firstName"
            maxLength={75}
            value={firstName}
            onChange={e => { if (personNameInputAllowed({ type: 'text', label: 'First name' }, e.target.value, firstName)) onChange('firstName', e.target.value); }}
            placeholder="Enter first name"
            className={errors.firstName ? 'border-destructive' : ''}
          />
          {errors.firstName && <p className="text-sm text-destructive">{errors.firstName}</p>}
        </div>
        <div className="space-y-2">
          <Label htmlFor="lastName">Last Name <span className="text-destructive ml-0.5" aria-hidden="true">*</span></Label>
          <Input
            id="lastName"
            maxLength={75}
            value={lastName}
            onChange={e => { if (personNameInputAllowed({ type: 'text', label: 'Last name' }, e.target.value, lastName)) onChange('lastName', e.target.value); }}
            placeholder="Enter last name"
            className={errors.lastName ? 'border-destructive' : ''}
          />
          {errors.lastName && <p className="text-sm text-destructive">{errors.lastName}</p>}
        </div>
        <div className="space-y-2">
          <Label htmlFor="telephone">Telephone <span className="text-destructive ml-0.5" aria-hidden="true">*</span></Label>
          <CountryTelephoneInput
            label="Telephone"
            country={telephoneCountry}
            onCountryChange={code => onChange('telephone__phone_country', code)}
            value={telephone}
            onChange={value => onChange('telephone', value)}
            onBlur={() => undefined}
            invalid={!!errors.telephone}
          />
          {errors.telephone && <p className="text-sm text-destructive">{errors.telephone}</p>}
        </div>
        <div className="space-y-2">
          <Label htmlFor="email">Email <span className="text-destructive ml-0.5" aria-hidden="true">*</span></Label>
          <Input
            id="email"
            maxLength={100}
            type="email"
            value={email}
            onChange={e => onChange('email', e.target.value)}
            placeholder="Enter email address"
            aria-invalid={!!emailError}
            className={emailError ? 'border-destructive' : ''}
          />
          {emailError && <p className="text-sm text-destructive">{emailError}</p>}
        </div>
      </div>
    </div>
  );
}
