# db

- Draft example data lives in `db/seed.sql` (auto-replayed, must stay under 2 MB, INSERT-only, sanitised: no accounts except the invented demo user, no business records, logs or secrets); larger configuration sets live in `db/snapshots/NN-*.sql` and are applied by hand after the seed, in file-name order, one transaction each — so new drafts start usable without exceeding the seed size cap.
