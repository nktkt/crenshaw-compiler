#!/bin/bash
# run.sh - run all .tny stress tests against ../tiny2 and diff against .expected
set -u

cd "$(dirname "$0")"

if [ ! -x ../tiny2 ]; then
    echo "ERROR: ../tiny2 not found or not executable. Build it first." >&2
    exit 2
fi

pass=0
fail=0
total=0
failed_names=""

for src in *.tny; do
    [ -e "$src" ] || continue
    name="${src%.tny}"
    expected_file="${name}.expected"
    input_file="${name}.input"
    total=$((total + 1))

    if [ ! -f "$expected_file" ]; then
        echo "FAIL: $name (missing $expected_file)"
        fail=$((fail + 1))
        failed_names="$failed_names $name"
        continue
    fi

    if [ -f "$input_file" ]; then
        actual=$(../tiny2 "$src" < "$input_file" 2>&1)
    else
        actual=$(../tiny2 "$src" < /dev/null 2>&1)
    fi
    rc=$?

    expected=$(cat "$expected_file")

    if [ "$actual" = "$expected" ] && [ $rc -eq 0 ]; then
        echo "PASS: $name"
        pass=$((pass + 1))
    else
        echo "FAIL: $name (rc=$rc)"
        echo "  expected: $(printf '%q' "$expected")"
        echo "  actual:   $(printf '%q' "$actual")"
        fail=$((fail + 1))
        failed_names="$failed_names $name"
    fi
done

echo
echo "=== Summary: $pass/$total passed ==="
if [ $fail -eq 0 ]; then
    exit 0
else
    echo "Failed:$failed_names"
    exit 1
fi
