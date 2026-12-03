import cocotb
import os
import sys
from math import log
import logging
from pathlib import Path
from cocotb.clock import Clock
from cocotb.triggers import Timer, ClockCycles, RisingEdge, FallingEdge, ReadOnly,with_timeout
from cocotb.utils import get_sim_time as gst
from cocotb_tools.runner import get_runner
test_file = os.path.basename(__file__).replace(".py","")

@cocotb.test()
async def test_zero_input(dut):
    """cocotb test for square_wave_gen"""
    dut._log.info("Starting...")
    HALF_PERIOD = 113400
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    dut.rst.value = 1
    await ClockCycles(dut.clk,3)
    dut.rst.value = 0
    await FallingEdge(dut.clk)
    assert dut.pcm_out.value == 0x4000
    await ClockCycles(dut.clk, HALF_PERIOD)
    await FallingEdge(dut.clk)
    assert dut.pcm_out.value == 0xC000
    await ClockCycles(dut.clk, HALF_PERIOD)
    await FallingEdge(dut.clk)
    assert dut.pcm_out.value == 0x4000

def square_wave_runner():
    """Square Wave Tester."""
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "sound" / "square_wave_gen.sv"]
    build_test_args = ["-Wall"]
    parameters = {}
    hdl_toplevel = "square_wave_gen"
    sys.path.append(str(proj_path / "sim"))
    runner = get_runner(sim)
    runner.build(
        sources=sources,
        hdl_toplevel=hdl_toplevel,
        always=True,
        build_args=build_test_args,
        parameters=parameters,
        timescale = ('1ns','1ps'),
        waves=True
    )
    run_test_args = []
    runner.test(
        hdl_toplevel=hdl_toplevel,
        test_module="test_square_wave",
        test_args=run_test_args,
        waves=True
    )

if __name__ == "__main__":
    square_wave_runner()