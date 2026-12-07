#!/usr/bin/env bash
# Run this copy and save a separate set of logs each time.
set -euo pipefail
cd "$(dirname "$0")"
project=${POPGEN_COMPOSE_PROJECT:-pg-popgen-submission}
command -v python3 >/dev/null || { echo "Python 3 is needed to write the final answers." >&2; exit 1; }
run_id="$(date +%Y%m%d_%H%M%S)_$$"
database="popgen_run_${run_id}"
logs="$PWD/output/$run_id"
mkdir -p "$logs"
trap 'code=$?; printf "Exit code: %s\n" "$code" >> "$logs/status.txt"; if [ "$code" -ne 0 ]; then printf "Run stopped. Logs: %s\n" "$logs" >&2; fi' EXIT
printf 'Database: %s\nLogs: %s\n' "$database" "$logs" | tee "$logs/status.txt"
docker compose -p "$project" up -d --build --wait 2>&1 | tee "$logs/01-startup.txt"
docker compose -p "$project" exec -T db psql -X -U postgres -d popgen_test -c 'SELECT version();' 2>&1 | tee "$logs/02-environment.txt"
docker compose -p "$project" exec -T db sh /work/scripts/test_components.sh 2>&1 | tee "$logs/03-build-and-tests.txt"
docker compose -p "$project" exec -T db sh /work/scripts/run_course.sh /work/data/local/genomics-dataset "$database" 2>&1 | tee "$logs/04-execution-logs.txt"

# Run the instructor's checks in their separate scratch database.
docker compose -p "$project" exec -T -u postgres db psql -X -d postgres -v ext=popgen -f /work/tests/check.sql 2>&1 | tee "$logs/05-instructor-check.txt"
passed=$(grep -c '^PASS' "$logs/05-instructor-check.txt" || true)
if [ "$passed" -ne 22 ] || grep -Eq '^(FAIL|MISSING|ERROR)|ERROR:|FATAL:' "$logs/05-instructor-check.txt"; then
    echo "Instructor check failed: expected 22 PASS lines. See 05-instructor-check.txt." >&2
    exit 1
fi
printf 'Instructor check: 22/22 PASS\n' | tee -a "$logs/status.txt"
python3 scripts/summarize_run.py "$logs"
printf '\nFinished successfully. Output: %s\n' "$logs"
printf 'To stop this database: docker compose -p %s stop\n' "$project"
