#!/usr/bin/env bash
# Runs SQL contracts and pgTAP suites; SQL errors, failed tests and incomplete TAP all fail.
set -uo pipefail
if [ "$#" -eq 0 ]; then echo 'Supply at least one database test file.' >&2; exit 2; fi
connection=()
# Explicit local PG settings win over inherited legacy credentials. Never run fixtures on Cloud.
if [ -n "${PGHOST:-}" ]; then
  if [[ "$PGHOST" != /tmp/* && "$PGHOST" != localhost && "$PGHOST" != 127.0.0.1 && "$PGHOST" != ::1 ]]; then
    echo 'Refused: database tests require an isolated local database.' >&2; exit 2
  fi
elif [ -n "${SUPABASE_DB_URL:-}" ]; then
  if [[ ! "$SUPABASE_DB_URL" =~ @(localhost|127\.0\.0\.1|\[::1\])(:[0-9]+)?/ ]]; then
    echo 'Refused: database tests require an isolated local database.' >&2; exit 2
  fi
  connection=("$SUPABASE_DB_URL")
else
  echo 'Refused: explicitly select an isolated local database.' >&2; exit 2
fi
total_ok=0; total_fail=0
for f in "$@"; do
  out=$(psql "${connection[@]}" -X -q -A -t -v ON_ERROR_STOP=1 -f "$f" 2>&1)
  rc=$?
  ok=$(printf '%s\n' "$out" | grep -cE '^[[:space:]]*ok [0-9]+' || true)
  bad=$(printf '%s\n' "$out" | grep -cE '^[[:space:]]*not ok [0-9]+' || true)
  err=$(printf '%s\n' "$out" | grep -cE '^(psql:.*(ERROR|FATAL)|ERROR|Bail out!)' || true)
  plan=$(printf '%s\n' "$out" | sed -nE 's/^[[:space:]]*1\.\.([0-9]+)[[:space:]]*$/\1/p')
  incomplete=0
  if grep -qE '\b(plan|no_plan)[[:space:]]*\(' "$f"; then
    if [[ ! "$plan" =~ ^[0-9]+$ ]] || [ "$((ok+bad))" -ne "${plan:-0}" ]; then incomplete=1; fi
  fi
  if printf '%s\n' "$out" | grep -qE 'Looks like you (planned|failed)|Bad plan|No plan found'; then incomplete=1; fi
  echo "=== $f : rc=$rc ok=$ok not_ok=$bad errors=$err incomplete=$incomplete"
  # Keep complete diagnostics: a successful shell exit must never hide SQL or TAP failures.
  printf '%s\n' "$out"
  total_ok=$((total_ok+ok))
  if [ "$rc" -ne 0 ] || [ "$bad" -ne 0 ] || [ "$err" -ne 0 ] || [ "$incomplete" -ne 0 ]; then
    total_fail=$((total_fail+1))
  fi
done
echo "TOTAL ok=$total_ok failed_files=$total_fail"
[ "$total_fail" -eq 0 ]
