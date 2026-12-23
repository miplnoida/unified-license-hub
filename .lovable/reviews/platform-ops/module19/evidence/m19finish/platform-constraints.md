# Platform constraints checked for the remaining Module 19 cases

Checked through Lovable's documentation search on 2026-12-23.

- Database backups: https://docs.lovable.dev/features/database-backups
  - Built-in backups are daily and retained for roughly 14 days.
  - The newest backup time is shown in More → Database → Manage → Backups.
  - Built-in restore always replaces the database of the project being restored; it cannot target a separate rehearsal project.
  - A separate recovery rehearsal requires exporting the database and restoring that export into a separate Postgres or Supabase project.
  - Storage files are not included in database backups and are unchanged by restore.
- Version history: https://docs.lovable.dev/features/projects/history
- Publishing: https://docs.lovable.dev/features/publish
  - A release rollback uses History to revert to an earlier saved version, then Publish.
  - Restoring the newer release uses History to revert to that saved version, then Publish again.
  - Reverting changes code only; database data is not rolled back.

No restore, revert or publish was performed in this run. The three backup cases remain Blocked and T19-08-A remains Partial.
