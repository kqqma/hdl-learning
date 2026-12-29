#!/usr/bin/env bash
# usage: ./run.sh mem   -> assembles asm/mem.s, runs test_mem.py
set -euo pipefail
./asm2hex.sh "asm/$1.s"
make BLOCK="${2:-cpu}" COCOTB_TEST_MODULES="test_$1"
