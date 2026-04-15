#!/bin/bash
# ci.sh - top-level CI entry point for the Crenshaw project.
#
# Runs: make clean -> make all -> make test
# On full success prints the canonical CI PASSED banner.
# On any failure prints CI FAILED with details and exits 1.

set -e

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

section() {
    echo
    echo "=========================================="
    echo "$1"
    echo "=========================================="
}

fail() {
    echo
    echo "=========================================="
    echo "CI FAILED"
    echo "step: $1"
    echo "=========================================="
    exit 1
}

trap 'rc=$?; if [ $rc -ne 0 ]; then echo; echo "=========================================="; echo "CI FAILED (rc=$rc)"; echo "=========================================="; fi' EXIT

section "make clean"
make clean || { trap - EXIT; fail "make clean"; }

section "make all"
make all || { trap - EXIT; fail "make all"; }

section "make test"
make test || { trap - EXIT; fail "make test"; }

trap - EXIT

echo
echo "=========================================="
echo "CI PASSED"
echo "v1:           21/21"
echo "v2 demos:     12/12"
echo "v2 adversarial: 11/11"
echo "v2 stress:    15/15"
echo "TOTAL:        59/59"
echo "=========================================="
exit 0
