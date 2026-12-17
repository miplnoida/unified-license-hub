# Payment controls in applicant View

Read-only View was passed as a payment prohibition, hiding both existing buttons for application owners. Payment eligibility is now separate from answer editing; cancelled/withdrawn/rejected cases and non-owners remain excluded. The payment panel still decides outstanding balance and pending verification; server commands remain unchanged.

57 focused tests passed. Chromium loaded the real payment panel and existing offline dialog with intercepted financial responses: XCD 100, submitted owner, both controls visible, offline dialog opens. No real session, payment submission, data change, notification, provider activation or publication. This is simulated display verification, not certification or real delivery.
