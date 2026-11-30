# Rollback: E3 QA function changes (commit e03769ed6)
Restore both files from commit 36e0bf796, then redeploy toggle-user-status and manage-web-user:
- git restore --source=36e0bf796 supabase/functions/toggle-user-status/index.ts supabase/functions/manage-web-user/index.ts
- redeploy the two functions
Effect: the QA password-reset email skip and the replace_qa_email action are removed. No data migration is needed; the QA accounts keep their @qa.olras.invalid addresses.
