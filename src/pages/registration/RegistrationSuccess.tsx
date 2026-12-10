import { useLocation } from 'react-router-dom';
import { SubmissionAcknowledgement } from '@/components/applications/SubmissionAcknowledgement';

export default function RegistrationSuccess() {
  const location = useLocation();
  const registrationReference =
    (location.state as any)?.registrationReference || 'REG-XXXX-XXXXXX';
  const submittedAt = (location.state as any)?.submittedAt || new Date().toISOString();
  // The form can hold two emails (applicant and point of contact). Name the one
  // the account was created with, so the applicant signs in with the right one.
  const signInEmail = String((location.state as any)?.signInEmail || '').trim();
  const signInNote = signInEmail
    ? `To sign in, use ${signInEmail} and the password you created on this form.`
    : 'To sign in, use the email address you entered beside your password and the password you created on this form.';

  return (
    <div className="min-h-screen bg-background flex items-center justify-center p-4">
      <SubmissionAcknowledgement
        title="Registration Submitted"
        message="Your registration has been received and is awaiting approval."
        referenceNumber={registrationReference}
        submittedAt={submittedAt}
        status="Pending approval"
        nextStep={`The regulator will review your registration. ${signInNote}`}
        dashboardHref="/"
        dashboardLabel="Back to Home"
        trackHref={null}
      />
    </div>
  );
}
