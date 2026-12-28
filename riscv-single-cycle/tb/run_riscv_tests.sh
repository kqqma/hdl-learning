#!/usr/bin/env bash
# usage: ./run_riscv_tests.sh            -> run all rv32ui tests
#        ./run_riscv_tests.sh add lb sw  -> run only these
set -uo pipefail
P=riscv64-unknown-elf
ISA=riscv-tests/isa
OUT=sim_build/riscv; mkdir -p "$OUT"
SKIP=" ma_data fence_i "

if [ $# -gt 0 ]; then TESTS="$*"
else TESTS=$(cd $ISA/rv32ui && ls *.S | sed 's/\.S$//'); fi

pass=0; fail=0
for t in $TESTS; do
    case "$SKIP" in *" $t "*) printf '%-10s SKIP\n' "$t"; continue;; esac
    if ! { $P-gcc -march=rv32i -mabi=ilp32 -nostdlib -nostartfiles -static \
              -Wl,--build-id=none -Wl,--no-warn-rwx-segments \
              -Irvtest_env -I$ISA/macros/scalar -Trvtest_env/link.ld \
              -o "$OUT/$t.elf" "$ISA/rv32ui/$t.S" &&
           $P-objcopy -O binary "$OUT/$t.elf" "$OUT/$t.bin"; } > "$OUT/$t.log" 2>&1
    then printf '%-10s BUILD ERROR (see %s)\n' "$t" "$OUT/$t.log"; fail=$((fail+1)); continue; fi
    # same image in both memories: code is read from imem, data from dmem
    od -An -v -tx4 -w4 "$OUT/$t.bin" | tr -d ' ' > program.hex
    cp program.hex data.hex
    if make BLOCK=cpu COCOTB_TEST_MODULES=test_riscv > "$OUT/$t.log" 2>&1
    then printf '%-10s PASS\n' "$t"; pass=$((pass+1))
    else printf '%-10s FAIL  %s\n' "$t" "$(grep -m1 -oE 'AssertionError: .*' "$OUT/$t.log")"; fail=$((fail+1)); fi
done
: > data.hex
echo "---- $pass passed, $fail failed"
[ "$fail" -eq 0 ]
