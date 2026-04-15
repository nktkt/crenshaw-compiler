#!/bin/bash
# Verify all 7 Crenshaw chapters compile and produce expected output.
set -e
cd "$(dirname "$0")"

pass=0
fail=0
total=0

check() {
   total=$((total+1))
   if [ "$2" = "$3" ]; then
      echo "  PASS: $1"
      pass=$((pass+1))
   else
      echo "  FAIL: $1"
      echo "    expected: $3"
      echo "    got:      $2"
      fail=$((fail+1))
   fi
}

echo "=== Ch1 cradle ==="
fpc -Mfpc -v0 cradle.pas > /dev/null
out=$(echo "X" | ./cradle | tr -d '\n')
check "cradle reads 'X'" "$out" "cradle OK, first char = 'X'"

echo "=== Ch2-3 expression ==="
fpc -Mfpc -v0 expression.pas > /dev/null
out=$(echo "a=1+2" | ./expression | grep -c "MOVE")
check "a=1+2 emits 4 MOVEs" "$out" "4"
out=$(echo "x=(a+b)*c" | ./expression | grep -c "MULS")
check "(a+b)*c emits MULS" "$out" "1"
out=$(echo "y=-a+b" | ./expression | grep -c "CLR D0")
check "unary minus emits CLR D0" "$out" "1"

echo "=== Ch4 interpreter ==="
fpc -Mfpc -v0 interpreter.pas > /dev/null
out=$(printf 'a=2+3*4\n!a\n.\n' | ./interpreter | tr -d ' \n')
check "2+3*4 = 14" "$out" "14"
out=$(printf 'a=10\nb=(a-5)*2\n!b\n.\n' | ./interpreter | tr -d ' \n')
check "(10-5)*2 = 10" "$out" "10"
out=$(printf 'a=100/5\n!a\n.\n' | ./interpreter | tr -d ' \n')
check "100/5 = 20" "$out" "20"

echo "=== Ch5 control ==="
fpc -Mfpc -v0 control.pas > /dev/null
out=$(printf 'ia=blc=dee' | ./control | grep -c "^L[0-9]*:")
check "if/else has 2 labels" "$out" "2"
out=$(printf 'wa=bee' | ./control | grep -c "BRA L0")
check "while has BRA L0" "$out" "1"

echo "=== Ch6 boolean ==="
fpc -Mfpc -v0 boolean.pas > /dev/null
out=$(printf 'a=b' | ./boolean | grep -c "SEQ")
check "a=b emits SEQ" "$out" "1"
out=$(printf 'a<b&c>d' | ./boolean | grep -c "AND (SP)")
check "a<b & c>d emits AND" "$out" "1"
out=$(printf '!T|F' | ./boolean | grep -c "EOR #-1")
check "!T emits NOT (EOR #-1)" "$out" "1"
out=$(printf '!T|F' | ./boolean | grep -c "OR (SP)")
check "|F emits OR" "$out" "1"

echo "=== Ch7 kiss (scanner) ==="
fpc -Mfpc -v0 kiss.pas > /dev/null
out=$(printf 'PROGRAM foo VAR x\nBEGIN x=42 END.\n' | ./kiss | grep -c "KEYWORD")
check "sees 4 keywords" "$out" "4"
out=$(printf 'WHILE x > 10 READ y ENDWHILE.\n' | ./kiss | grep -c "KEYWORD")
check "WHILE/READ/ENDWHILE detected" "$out" "3"

echo "=== Ch10-15 tiny (full compiler) ==="
fpc -Mfpc -v0 tiny.pas > /dev/null
out=$(./tiny < test1.tny | grep -c "DC 0")
check "test1: 3 vars allocated" "$out" "3"
out=$(./tiny < test1.tny | grep -c "BSR WRITE")
check "test1: WRITE emitted" "$out" "1"
out=$(./tiny < test2.tny | grep -c "^L[01]:")
check "test2: WHILE has 2 labels" "$out" "2"
out=$(./tiny < test2.tny | grep -c "BSR READ")
check "test2: READ emitted" "$out" "1"
out=$(./tiny < test3.tny | grep -c "^L[01]:")
check "test3: IF/ELSE has 2 labels" "$out" "2"
out=$(./tiny < test3.tny | grep -c "BSR READ")
check "test3: READ emitted twice" "$out" "2"

echo
echo "========================================"
echo "RESULT: $pass/$total passed, $fail failed"
echo "========================================"
[ $fail -eq 0 ] && exit 0 || exit 1
