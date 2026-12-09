import { beforeEach, describe, expect, it } from 'vitest';
import { validateEmailFieldSettings } from '@/lib/emailFieldValidation';
import { resetEmailFieldRuntimeStates, setEmailFieldRuntimeState } from '@/lib/emailFieldRuntimeState';
import { EMAIL_NOT_VERIFIED_MESSAGE } from '@/lib/emailFieldConfig';
import { VERIFICATION_CODE_REQUIRED_MESSAGE } from '@/lib/registrationEmailVerification';

describe('registration verification-code validation', () => {
  beforeEach(() => resetEmailFieldRuntimeStates());

  it('asks for the verification code when one was requested but the field is not verified', () => {
    setEmailFieldRuntimeState('contactEmail', {
      email: 'applicant@example.com',
      verified: false,
      codeSent: true,
      unique: 'idle',
    });

    expect(validateEmailFieldSettings({
      field: { type: 'email', validation: { requireEmailVerification: true } },
      fieldKey: 'contactEmail',
      value: 'applicant@example.com',
    })).toBe(VERIFICATION_CODE_REQUIRED_MESSAGE);
  });

  it('keeps the request-and-verify guidance before a code is sent', () => {
    setEmailFieldRuntimeState('contactEmail', {
      email: 'applicant@example.com',
      verified: false,
      codeSent: false,
      unique: 'idle',
    });

    expect(validateEmailFieldSettings({
      field: { type: 'email', validation: { requireEmailVerification: true } },
      fieldKey: 'contactEmail',
      value: 'applicant@example.com',
    })).toBe(EMAIL_NOT_VERIFIED_MESSAGE);
  });

  it('does not ask for a code after verification succeeds', () => {
    setEmailFieldRuntimeState('contactEmail', {
      email: 'applicant@example.com',
      verified: true,
      codeSent: true,
      unique: 'idle',
    });

    expect(validateEmailFieldSettings({
      field: { type: 'email', validation: { requireEmailVerification: true } },
      fieldKey: 'contactEmail',
      value: 'applicant@example.com',
    })).toBeNull();
  });
});
