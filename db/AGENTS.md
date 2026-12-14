# db

- Draft example data lives in `db/seed.sql` (auto-replayed, must stay under 2 MB, INSERT-only, sanitised: no accounts except the invented demo user, no business records, logs or secrets); larger configuration sets live in `db/snapshots/NN-*.sql` and are applied by hand after the seed, in file-name order, one transaction each — so new drafts start usable without exceeding the seed size cap.
- Invented staff needed for a checked journey (reserved `@qa.olras.invalid` addresses, throwaway password) live only in a `db/snapshots` file applied by hand, never in `db/seed.sql` — so new drafts start with the single demo account and extra sign-ins exist only where a journey needs them.
