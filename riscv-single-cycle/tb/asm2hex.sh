#!/usr/bin/env bash
# usage: ./asm2hex.sh asm/first.s   -> writes program.hex
set -euo pipefail
P=riscv64-unknown-elf
ELF=$(mktemp); BIN=$(mktemp)
trap 'rm -f "$ELF" "$BIN"' EXIT

$P-gcc -march=rv32i -mabi=ilp32 -nostdlib -nostartfiles \
       -Wl,-Ttext=0x0 -Wl,--build-id=none -o "$ELF" "$1"
$P-objcopy -O binary -j .text "$ELF" "$BIN"
od -An -v -tx4 -w4 "$BIN" | tr -d ' ' > program.hex
$P-objdump -d -M no-aliases,numeric "$ELF"
: > data.hex
