# Employee setup email

## Confirmed cause
Employee Management called create-web-user without send_email, so its email branch never ran. Target profile exists (created 2026-12-17); no matching dispatch-log row was returned. Existing app email settings enable SMTP and the existing primary provider. Lovable managed sender-domain setup is not started; this does not prove the existing provider's deliverability.

## Correction
Employee screen explicitly requests the setup email. create-web-user independently requests it for employee accounts; existing server-only send-notification retains QA-origin checks and provider routing. Account creation returns accepted/not_sent/not_requested. The dialog differentiates provider acceptance from delivery, and explains failed sends. No passwords are emailed. No existing account was changed or retried.

## Checks
Five mocked email-outcome tests: acceptance, HTTP-200 failure, QA withholding, transport error/throw, not-requested. Combined 62 tests passed, build OK. create-web-user deployed successfully. No real employee creation, real send, recovery link generation, password use, authentication changes, historical retry or scheduler activation. Inbox delivery and live Employee Management journey remain unverified.
