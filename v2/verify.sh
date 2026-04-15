#!/bin/bash
# verify.sh - build tiny2, run the 5 demos, check their output, print PASS/FAIL
set -u

cd "$(dirname "$0")"

echo "=== Building tiny2 ==="
if ! fpc -Mfpc tiny2.pas > /tmp/tiny2_build.log 2>&1; then
    echo "BUILD FAIL"
    cat /tmp/tiny2_build.log
    exit 1
fi
echo "Build OK"
echo

pass=0
fail=0
total=0

run_test() {
    local name="$1"
    local src="$2"
    local expected="$3"
    local stdin_data="$4"
    total=$((total + 1))

    local actual
    if [ -n "$stdin_data" ]; then
        actual=$(./tiny2 "$src" <<< "$stdin_data" 2>/dev/null)
    else
        actual=$(./tiny2 "$src" 2>/dev/null)
    fi
    local rc=$?

    if [ "$actual" = "$expected" ] && [ $rc -eq 0 ]; then
        echo "PASS: $name"
        pass=$((pass + 1))
    else
        echo "FAIL: $name"
        echo "  expected: $(printf '%q' "$expected")"
        echo "  actual:   $(printf '%q' "$actual")"
        echo "  rc:       $rc"
        fail=$((fail + 1))
    fi
}

run_test "demo1 arithmetic"          demo1.tny $'11\n14'    ""
run_test "demo2 while sum 1..10"     demo2.tny $'55'        "10"
run_test "demo3 factorial recursion" demo3.tny $'120'       ""
run_test "demo4 comments/relops/and" demo4.tny $'1'         ""
run_test "demo5 proc params + local" demo5.tny $'703'       ""
run_test "demo6 readch/writech"      demo6.tny $'A\n65'     "A"
run_test "demo7 char init + promote" demo7.tny $'Z\nc'      ""
run_test "demo8 FUNCTION fact(5)"    demo8.tny $'120'       ""
run_test "demo9 short-circuit AND"   demo9.tny $'0'         "0"
run_test "demo10 BYTE+LONG=WORD"     demo10.tny $'1100'     ""
run_test "demo11 narrowing truncate" demo11.tny $'44'       ""
run_test "demo12 CHAR arithmetic"    demo12.tny $'F'        ""

echo
echo "=== Summary: $pass/$total passed ==="
if [ $fail -eq 0 ]; then
    echo "ALL TESTS PASS"
    exit 0
else
    echo "SOME TESTS FAILED"
    exit 1
fi
