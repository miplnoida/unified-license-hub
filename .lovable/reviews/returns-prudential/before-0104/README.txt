05067557b17dbd888c3834ab238ddaa4|19

Before migration 0104 none of these routines existed, so there are no previous bodies to restore:
  returns_save_form_check(jsonb)
  returns_set_form_check_active(uuid, boolean, text)
  returns_form_check_field_options(uuid)
  returns_config_scope_require(uuid)
  returns_form_check_fields(uuid)
The first line above is the fingerprint and row count of the 19 pre-existing form checks in this draft
(md5 of all rows ordered by id), taken after the migration; verify-fix05 step E1 shows it is unchanged
by the commands. Table definition, policies and table grants of return_form_validation_rules were not
changed (authenticated: read only; no insert/update/delete grant; unused staff write policy left as is).
returns_validate_filing was not changed.
