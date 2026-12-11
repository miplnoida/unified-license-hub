Bodies saved from the isolated draft on 2026-12-11, before migration 0110_group_consolidation_runs (Fix 10).
group_member_ratios, group_data_coverage, group_consolidated_recompute, prudential_group_consolidated, tg_gcm_validate
and the two write rules (gcs_write, grs_write) are what rollback-0110.sql restores. prudential_group_periods was read
only and is unchanged. group_member_camels and group_member_breaches did not exist before 0111.
