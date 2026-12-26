import { useEffect, useMemo, useState } from 'react';
import { verifiedAddressHasAccount } from '@/lib/registrationEmailVerified';
import type { RegFormSchema } from '@/types/registrationForm';
import { normalizeEmailValue, isValidEmail, resolvePrimaryEmailField } from '@/lib/primaryEmailValidation';

export type EmailUniquenessStatus = 'idle' | 'checking' | 'available' | 'taken';

/**
 * Tells the owner of a verified address that it already has an account. Until the address has been
 * verified by code in this browser the status stays 'idle', so nobody can look up other people.
 * Optionally resolves the dynamic field name so callers can show inline errors.
 */
export function usePrimaryUserEmailUniqueness(email: string, schema?: RegFormSchema | null) {
  const [status, setStatus] = useState<EmailUniquenessStatus>('idle');
  const value = normalizeEmailValue(email);
  const field = useMemo(() => resolvePrimaryEmailField(schema), [schema]);
  const fieldName = field?.fieldName;

  useEffect(() => {
    if (!value || !isValidEmail(value)) {
      setStatus('idle');
      return;
    }
    setStatus('checking');
    const timer = setTimeout(async () => {
      setStatus(await verifiedAddressHasAccount(value) ? 'taken' : 'idle');
    }, 500);
    return () => clearTimeout(timer);
  }, [value]);

  return { status, value, fieldName, field };
}
