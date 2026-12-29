import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, ClockCycles, with_timeout

DIV = 434                      # clock cycles per bit: 50 MHz / 115200
BYTE_NS = 10 * DIV * 20        # one 10-bit frame, 20 ns per cycle


async def receive_byte(dut, div):
    await FallingEdge(dut.tx)            # start bit begins
    await ClockCycles(dut.clk, div // 2) # go to the middle of the start bit
    assert dut.tx.value == 0, "start bit not low at midpoint"

    byte = 0
    for i in range(8):
        await ClockCycles(dut.clk, div)  # middle of the next bit
        byte |= int(dut.tx.value) << i   # lowest bit arrives first

    await ClockCycles(dut.clk, div)      # middle of the stop bit
    assert dut.tx.value == 1, "stop bit not high"
    return byte


@cocotb.test()
async def test_hello(dut):
    cocotb.start_soon(Clock(dut.clk, 20, unit="ns").start())  # 50 MHz
    dut.reset.value = 1
    await ClockCycles(dut.clk, 2)
    await FallingEdge(dut.clk)
    dut.reset.value = 0

    text = ""
    for _ in range(5):                   # 5 characters in "Hello"
        byte = await with_timeout(receive_byte(dut, DIV), 2 * BYTE_NS, "ns")
        text += chr(byte)                # number -> character

    assert text == "Hello", f"got {text!r}, expected 'Hello'"