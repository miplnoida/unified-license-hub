# Application date format

- Required display: yyyy-mm-dd; timestamps retain local time.
- Native date inputs retain their values, required/min/max, keyboard and calendar semantics; locale-specific painted date text is replaced by the ISO value.
- Date-only strings are validated without timezone conversion. Application dates, payment dates, RFI deadlines, document dates, activity dates and decision previews reuse the shared formatter.
- 35 targeted date/form/review tests passed. Existing SweetAlert stylesheet parsing warning in jsdom remains; no test failed.
- Preview build OK.
- Playwright component check: changed Start date from 2021-02-27 to 2025-06-05 and read back the same value in Review & Acknowledge, under en-US/America-Los_Angeles and en-GB/Asia-Kolkata. Both screenshots visibly confirm yyyy-mm-dd; no runtime errors. Browser screenshots are temporary under /tmp/browser/application-dates.
- This is not signed-in functional certification: the real applicant route redirected to login. No approved existing synthetic applicant session was available; no records or permissions changed.
