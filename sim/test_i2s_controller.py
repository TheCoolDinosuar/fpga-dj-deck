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
    """cocotb test for i2s_controller"""
    dut._log.info("Starting...")
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    dut.rst.value = 1
    await ClockCycles(dut.clk,3)
    dut.rst.value = 0
    dut.sample.value = 0x5151
    sample = 0x5151
    await ClockCycles(dut.clk, 1)
    dut.sample.value = 0
    await ReadOnly()
    assert dut.bclk.value == 0
    assert dut.ws.value == 0
    assert dut.sd.value == ((sample >> 15) & 1)
    sample = sample << 1

    for i in range(31):
        await FallingEdge(dut.bclk)
        await ReadOnly()
        if i < 14 or i == 30:
            assert dut.ws.value == 0
        else:
            assert dut.ws.value == 1
        if i == 15:
            sample = 0x5151
        assert dut.sd.value == ((sample >> 15) & 1)
        sample = sample << 1
    

def i2s_controller_runner():
    """I2S Controller Tester."""
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "sound" /"i2s_controller.sv"]
    build_test_args = ["-Wall"]
    parameters = {}
    hdl_toplevel = "i2s_controller"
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
        test_module="test_i2s_controller",
        test_args=run_test_args,
        waves=True
    )

if __name__ == "__main__":
    i2s_controller_runner()