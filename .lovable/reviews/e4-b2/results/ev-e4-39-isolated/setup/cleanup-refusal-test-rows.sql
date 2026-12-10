-- EV-E4-39 isolated draft: removal of rows created by refusal tests that the server unexpectedly accepted.
-- D-ISO-19: fee saved under another regulator by a single-regulator administrator (config_save, HTTP 200). The change history keeps the CREATE entry.
DELETE FROM public.fee_configurations WHERE id='e0e7a2cd-19d9-4439-b6fd-094b41e26f5e' AND name='Co-operative Annual Supervision Levy';
