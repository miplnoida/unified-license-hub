import { supabase } from '@/integrations/supabase/client';

/** The only application details Finance receives when it may not open the application itself. */
export interface PaymentApplicationLabel {
  application_number: string | null;
  license_type: string | null;
  applicant_name: string | null;
}

/**
 * Application number, licence type and applicant name for payments whose application the
 * caller cannot open. The server returns them only for payments the caller may verify.
 */
export async function loadPaymentApplicationLabels(paymentIds: string[]): Promise<Record<string, PaymentApplicationLabel>> {
  const out: Record<string, PaymentApplicationLabel> = {};
  for (let i = 0; i < paymentIds.length; i += 500) {
    const { data, error } = await supabase.rpc('payment_application_labels' as any, { _payment_ids: paymentIds.slice(i, i + 500) });
    if (error) throw new Error(error.message);
    for (const row of (data as any[]) || []) {
      out[row.payment_id] = { application_number: row.application_number, license_type: row.license_type, applicant_name: row.applicant_name };
    }
  }
  return out;
}
