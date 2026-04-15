#!/bin/bash
# test-adversarial.sh - run v2 adversarial tests with hardcoded expected outputs.
#
# The adversarial tests in v2/adversarial/ have no .expected files,
# so the expected stdout for each test is encoded here.
#
# Another agent is concurrently fixing WRITE(x) semantics (currently prints
# with newline, fix will print without). If that fix lands, update the
# affected expected strings in this single file.

set -u

ROOT="$(cd "$(dirname "$0")" && pwd)"
V2="$ROOT/v2"
ADV="$V2/adversarial"
TINY2="$V2/tiny2"

if [ ! -x "$TINY2" ]; then
    echo "ERROR: $TINY2 not found or not executable. Build it first." >&2
    exit 2
fi

pass=0
fail=0
total=0
failed_names=""

# run_adv NAME STDIN EXPECTED
run_adv() {
    local name="$1"
    local stdin_data="$2"
    local expected="$3"
    local src="$ADV/${name}.tny"
    total=$((total + 1))

    if [ ! -f "$src" ]; then
        echo "FAIL: $name (missing $src)"
        fail=$((fail + 1))
        failed_names="$failed_names $name"
        return
    fi

    local actual rc
    if [ -n "$stdin_data" ]; then
        actual=$("$TINY2" "$src" <<< "$stdin_data" 2>/dev/null)
    else
        actual=$("$TINY2" "$src" < /dev/null 2>/dev/null)
    fi
    rc=$?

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
}

# Expected outputs per the task specification.
run_adv adv1_fib         ""         $'55'
run_adv adv2_nested      ""         $'30'
run_adv adv3_multiparam  ""         $'4321\n6789'
run_adv adv4_shadow      ""         $'5'
run_adv adv5_precedence  ""         $'12\n15\n14\n20\n2\n2\n-8'
run_adv adv6_shortcircuit ""        $'1\n2\n4'
run_adv adv7_readwrite   $'1\n2\n3' $'1 2 3\nsum=6'
run_adv adv8_passbyvalue ""         $'42'
run_adv adv9_deeprec     ""         $'5050'
run_adv adv10_boolcombo  ""         $'1\n11\n22\n33'
run_adv adv11_caseinsens ""         $'10'

echo
echo "=== Adversarial summary: $pass/$total passed ==="
if [ $fail -eq 0 ]; then
    exit 0
else
    echo "Failed:$failed_names"
    exit 1
fi
