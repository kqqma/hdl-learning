// Minimal riscv-tests environment: no CSRs, no traps.
// Result: a7 = 93 when finished, a0 = 0 for pass or the failing test number.
#ifndef RISCV_TEST_H
#define RISCV_TEST_H

#define RVTEST_RV32U
#define RVTEST_RV64U
#define TESTNUM gp

#define RVTEST_CODE_BEGIN .section .text.init; .globl _start; _start: li TESTNUM, 0;
#define RVTEST_CODE_END

#define RVTEST_PASS li a0, 0; li a7, 93; 1: j 1b;
#define RVTEST_FAIL mv a0, TESTNUM; li a7, 93; 1: j 1b;

#define EXTRA_DATA
#define RVTEST_DATA_BEGIN .align 4; .global begin_signature; begin_signature:
#define RVTEST_DATA_END   .align 4; .global end_signature; end_signature:

#endif
