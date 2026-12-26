import { toast } from 'sonner';

/** Says separately whether the account exists and whether its set-up email was accepted for sending. */
export function reportAccountCreated(who: string, email: string, setupEmailStatus: string | undefined) {
  if (setupEmailStatus === 'accepted') {
    toast.success(`${who} created. A password set-up email was accepted for sending to ${email}.`);
  } else if (setupEmailStatus === 'not_sent') {
    toast.warning(`${who} created, but the set-up email was not sent. Use Reset Password to send the link again.`);
  } else {
    toast.success(`${who} created.`);
  }
}

/** Test addresses cannot receive a link, so only they keep the password typed by staff. */
export const isTestAddress = (email: string) => /@qa\.olras\.invalid$/i.test(email.trim());
