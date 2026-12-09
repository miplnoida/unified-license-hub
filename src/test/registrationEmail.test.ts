import { describe, it, expect } from 'vitest';
import {
  resolveRegistrationEmail,
  resolveRegistrationPassword,
  resolveRegistrationFirstName,
  resolveRegistrationLastName,
  resolveRegistrationApplicantName,
  isValidEmail,
  registrationPasswordProblem,
} from '@/lib/registrationEmail';
import type { RegFormSchema } from '@/types/registrationForm';

const schema: RegFormSchema = [
  {
    id: 's1',
    title: 'Contact',
    rows: [
      {
        id: 'r1',
        columns: [
          {
            span: 12,
            field: {
              id: 'f1',
              type: 'email',
              label: 'Contact Email',
              fieldName: 'business_email',
              required: true,
            },
          },
        ],
      },
    ],
  },
];

describe('resolveRegistrationEmail', () => {
  it('returns trimmed lowercased static email when present', () => {
    expect(resolveRegistrationEmail('  User@Example.COM ', {})).toBe('user@example.com');
  });

  it('falls back to common dynamic key "email"', () => {
    expect(resolveRegistrationEmail('', { email: 'a@b.co' })).toBe('a@b.co');
  });

  it('falls back to common dynamic key "contact_email"', () => {
    expect(resolveRegistrationEmail('', { contact_email: 'c@d.io' })).toBe('c@d.io');
  });

  it('finds email in dynamic schema by type=email', () => {
    expect(resolveRegistrationEmail('', { business_email: 'X@Y.com' }, schema)).toBe('x@y.com');
  });

  it('finds email in dynamic schema by label or fieldName even when saved as text', () => {
    const textEmailSchema: RegFormSchema = [{
      id: 's1',
      title: 'Contact',
      rows: [{
        id: 'r1',
        columns: [{
          span: 12,
          field: {
            id: 'f1',
            type: 'text',
            label: 'Primary Email Address',
            fieldName: 'primary_contact',
            required: true,
          },
        }],
      }],
    }];
    expect(resolveRegistrationEmail('', { primary_contact: 'Legacy@Email.test' }, textEmailSchema)).toBe('legacy@email.test');
  });

  it('returns empty string when nothing provided', () => {
    expect(resolveRegistrationEmail('', {})).toBe('');
    expect(resolveRegistrationEmail(undefined, { email: '   ' })).toBe('');
  });

  it('static email wins over dynamic', () => {
    expect(resolveRegistrationEmail('static@x.com', { email: 'dyn@y.com' })).toBe('static@x.com');
  });
});

describe('resolveRegistrationPassword', () => {
  it('returns static password when present', () => {
    expect(resolveRegistrationPassword('Secret123!', {})).toBe('Secret123!');
  });

  it('falls back to common dynamic password keys', () => {
    expect(resolveRegistrationPassword('', { primary_user_password: 'Secret123!' })).toBe('Secret123!');
    expect(resolveRegistrationPassword('', { login_password: 'Secret456!' })).toBe('Secret456!');
  });

  it('finds password by type=password', () => {
    const passwordSchema: RegFormSchema = [{
      id: 's1',
      title: 'Account',
      rows: [{
        id: 'r1',
        columns: [{
          span: 12,
          field: {
            id: 'f1',
            type: 'password',
            label: 'Login Password',
            fieldName: 'custom_login_secret',
            required: true,
          },
        }],
      }],
    }];
    expect(resolveRegistrationPassword('', { custom_login_secret: 'Secret123!' }, passwordSchema)).toBe('Secret123!');
  });

  it('finds password by label or fieldName when legacy config saved it as text', () => {
    const legacyPasswordSchema: RegFormSchema = [{
      id: 's1',
      title: 'Account',
      rows: [{
        id: 'r1',
        columns: [
          {
            span: 6,
            field: {
              id: 'f1',
              type: 'text',
              label: 'Login Password',
              fieldName: 'account_secret',
              required: true,
            },
          },
          {
            span: 6,
            field: {
              id: 'f2',
              type: 'text',
              label: 'Confirm Password',
              fieldName: 'confirm_password_text',
              required: true,
            },
          },
        ],
      }],
    }];
    expect(resolveRegistrationPassword('', {
      account_secret: 'Secret123!',
      confirm_password_text: 'WrongValue!',
    }, legacyPasswordSchema)).toBe('Secret123!');
  });
});

describe('isValidEmail', () => {
  it('accepts valid emails', () => {
    expect(isValidEmail('a@b.co')).toBe(true);
  });
  it('rejects invalid emails', () => {
    expect(isValidEmail('not-an-email')).toBe(false);
    expect(isValidEmail('')).toBe(false);
    expect(isValidEmail('a@b')).toBe(false);
  });
});

import type { RegFormSchema as Schema } from '@/types/registrationForm';

function buildSchema(fields: { label: string; fieldName: string; type?: string }[]): Schema {
  return [{
    id: 's1',
    title: 'Step',
    rows: fields.map((f, i) => ({
      id: `r${i}`,
      columns: [{
        span: 12,
        field: {
          id: `f${i}`,
          type: (f.type as any) || 'text',
          label: f.label,
          fieldName: f.fieldName,
          required: true,
        },
      }],
    })),
  }];
}

describe('resolveRegistrationFirstName', () => {
  it('returns static value when present', () => {
    expect(resolveRegistrationFirstName('Alice', {})).toBe('Alice');
  });
  it('matches common dynamic keys', () => {
    expect(resolveRegistrationFirstName('', { given_name: 'Bob' })).toBe('Bob');
    expect(resolveRegistrationFirstName('', { primary_user_first_name: 'Carol' })).toBe('Carol');
  });
  it('matches custom builder fieldName by label', () => {
    const schema = buildSchema([{ label: 'First Name', fieldName: 'pu_fname' }]);
    expect(resolveRegistrationFirstName('', { pu_fname: 'Dan' }, schema)).toBe('Dan');
  });
  it('matches camelCase fieldName', () => {
    const schema = buildSchema([{ label: 'Name', fieldName: 'firstName' }]);
    expect(resolveRegistrationFirstName('', { firstName: 'Eve' }, schema)).toBe('Eve');
  });
  it('falls back to the first token from Full Legal Name', () => {
    const schema = buildSchema([{ label: 'Full Legal Name', fieldName: 'full_legal_name' }]);
    expect(resolveRegistrationFirstName('', { full_legal_name: 'Jane Mary Doe' }, schema)).toBe('Jane');
  });
});

describe('resolveRegistrationLastName', () => {
  it('matches surname/family_name keys', () => {
    expect(resolveRegistrationLastName('', { surname: 'Smith' })).toBe('Smith');
    expect(resolveRegistrationLastName('', { family_name: 'Jones' })).toBe('Jones');
  });
  it('matches by label "Family Name"', () => {
    const schema = buildSchema([{ label: 'Family Name', fieldName: 'pu_lname' }]);
    expect(resolveRegistrationLastName('', { pu_lname: 'Doe' }, schema)).toBe('Doe');
  });
  it('falls back to remaining tokens from Full Legal Name', () => {
    const schema = buildSchema([{ label: 'Full Legal Name', fieldName: 'full_legal_name' }]);
    expect(resolveRegistrationLastName('', { full_legal_name: 'Jane Mary Doe' }, schema)).toBe('Mary Doe');
  });
});

describe('resolveRegistrationApplicantName', () => {
  it('matches entity/legal/company keys', () => {
    expect(resolveRegistrationApplicantName('', { entity_name: 'Acme' })).toBe('Acme');
    expect(resolveRegistrationApplicantName('', { legal_name: 'Acme LLC' })).toBe('Acme LLC');
    expect(resolveRegistrationApplicantName('', { company_name: 'Acme Co' })).toBe('Acme Co');
  });
  it('matches by builder label "Business Name"', () => {
    const schema = buildSchema([{ label: 'Business Name', fieldName: 'biz' }]);
    expect(resolveRegistrationApplicantName('', { biz: 'Acme Biz' }, schema)).toBe('Acme Biz');
  });
  it('honors applicantNameCheck fieldName fallback', () => {
    expect(resolveRegistrationApplicantName('', { custom_name_field: 'Acme' }, null, 'custom_name_field')).toBe('Acme');
  });
  it('static wins over dynamic', () => {
    expect(resolveRegistrationApplicantName('Static Co', { entity_name: 'Other' })).toBe('Static Co');
  });
  it('prefers Full Legal Name over later unrelated entity-name fields', () => {
    const schema = buildSchema([
      { label: 'Full Legal Name', fieldName: 'full_legal_name' },
      { label: 'Entity Name', fieldName: 'shareholding_entity_name' },
    ]);
    expect(resolveRegistrationApplicantName('', {
      full_legal_name: 'Jane Doe',
      shareholding_entity_name: 'Other Entity',
    }, schema)).toBe('Jane Doe');
  });
});


describe('registrationPasswordProblem', () => {
  const credentials: RegFormSchema = [
    { id: 'a', title: 'Applicant', rows: [{ id: 'r0', columns: [{ span: 12, field: { id: 'n', type: 'text', label: 'Applicant Name', fieldName: 'applicant_name', required: true } }] }] },
    {
      id: 'b',
      title: 'Principal Point of Contact',
      rows: [{
        id: 'r1',
        columns: [
          { span: 6, field: { id: 'p', type: 'password', label: 'Password', fieldName: 'password', required: true } },
          { span: 6, field: { id: 'c', type: 'confirm_password', label: 'Confirm Password', fieldName: 'confirm_password', required: true } },
        ],
      }],
    },
  ] as RegFormSchema;

  it('accepts a password that equals its confirmation', () => {
    expect(registrationPasswordProblem({ password: 'Harbour#2026x', confirm_password: 'Harbour#2026x' }, credentials)).toBeNull();
  });

  it('refuses a password changed after it was confirmed and points at its step', () => {
    expect(registrationPasswordProblem({ password: 'Harbour#2026y', confirm_password: 'Harbour#2026x' }, credentials))
      .toEqual({ fieldName: 'confirm_password', stepIndex: 1, message: 'Passwords do not match' });
  });

  it('refuses a password with no confirmation and treats spaces and case as different', () => {
    expect(registrationPasswordProblem({ password: 'Harbour#2026x' }, credentials)?.fieldName).toBe('confirm_password');
    expect(registrationPasswordProblem({ password: 'Harbour#2026x ', confirm_password: 'Harbour#2026x' }, credentials)).not.toBeNull();
    expect(registrationPasswordProblem({ password: 'harbour#2026x', confirm_password: 'Harbour#2026x' }, credentials)).not.toBeNull();
  });

  it('has nothing to compare when the form has no confirmation box', () => {
    expect(registrationPasswordProblem({ password: 'Harbour#2026x' }, [credentials[0]] as RegFormSchema)).toBeNull();
  });
});
