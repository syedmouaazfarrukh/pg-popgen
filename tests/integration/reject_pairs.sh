#!/bin/sh
# Validate population guards on TEMP fixture tables in separate psql sessions.
set -eu
case_dir=$(mktemp -d /tmp/popgen-pair-cases.XXXXXX)
trap 'rm -rf "$case_dir"' EXIT
for scenario in missing_copy duplicate_copy missing_reference duplicate_reference wrong_reference_region; do
    case "$scenario" in
        missing_copy) mutation='DELETE FROM individual_seq WHERE ind_id=1 AND copy=1;' ;;
        duplicate_copy) mutation='INSERT INTO individual_seq SELECT * FROM individual_seq WHERE ind_id=1 AND copy=1;' ;;
        missing_reference) mutation='DELETE FROM reference_seq WHERE chrom(region(seq))=1;' ;;
        duplicate_reference) mutation='INSERT INTO reference_seq SELECT * FROM reference_seq WHERE chrom(region(seq))=1;' ;;
        wrong_reference_region) mutation="UPDATE reference_seq SET seq='1:1-5 ACGTA'::dna WHERE chrom(region(seq))=1;" ;;
    esac
    {
        printf '\\ir /work/tests/integration/components.sql\n'
        printf '%s\n' "$mutation"
        printf '\\ir /work/scripts/30_build_genotypes.sql\n'
    } > "$case_dir/case.sql"
    if psql -X -d contrib_regression -v ON_ERROR_STOP=1 -f "$case_dir/case.sql" > "$case_dir/out" 2>&1; then
        printf 'FAIL: %s was accepted\n' "$scenario" >&2
        exit 1
    fi
    if ! grep -q 'ERROR:  Missing/duplicate chromosome copies or references' "$case_dir/out"; then
        cat "$case_dir/out" >&2
        exit 1
    fi
    printf 'PASS: rejected %s\n' "$scenario"
done
