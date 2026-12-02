# S12 FINAL - compile check and rolled-back logic tests (2 Dec 2026)

Method: both routines of `sql/v3/s12-signup-trigger.sql` were created inside a test cancelled at the end; the live sign-up routine is unchanged (still the old text, confirmed afterwards).

| # | Sign-up details | Result |
|---|---|---|
| T1 | public, role super_admin + employee | applicant, no staff type, applicant role only |
| T2 | public, role admin | applicant |
| T3 | public, role licensee_primary + primary (today this WOULD create an institution Primary User) | applicant |
| T4 | public, role pre_licensee | pre-licence registrant (unchanged behaviour) |
| T5 | public, no role | applicant |
| T6 | marker forged inside the user-editable details | ignored -> applicant |
| T7 | server-provisioned employee, analyst | profile analyst / employee, no role granted here (roles come from the administration function) |
| T8 | server-provisioned Primary User | licensee_primary granted |
| T9 | server-provisioned Secondary User | licensee_secondary granted |
| T10 | server-provisioned, unknown role and type names | applicant |
| T11 | marker with a wrong value | ignored -> applicant |
| - | bootstrap Super Administrator email rule in the proposed routine | absent |

Marker: `app_metadata.olras_provisioned`. The public sign-up call can only supply user details (never app details), a signed-in user cannot edit app details, and the routine runs only once when the account row is created.
Not executed (needs the package applied): a real public sign-up attempt carrying the marker, and the four live journeys (applicant registration, pre-licence registration, employee creation, Primary User provisioning). They are listed as post-execution checks.
