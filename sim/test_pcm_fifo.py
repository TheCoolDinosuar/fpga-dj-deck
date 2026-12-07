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
async def test_fifo(dut):
    """cocotb test for pcm_fifo"""
    dut._log.info("Starting...")
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    dut.rst.value = 1
    await ClockCycles(dut.clk,3)
    dut.rst.value = 0
    dut.read.value = 1
    assert dut.empty.value == 1, "FIFO should be empty after reset"
    await ClockCycles(dut.clk, 1)
    dut.read.value = 0
    assert dut.sample_out.value == 0, "Sample out should be 0 when FIFO is empty"
    dut.write.value = 1
    dut.sample_in.value = 0x1234
    await ClockCycles(dut.clk, 1)
    dut.write.value = 0
    dut.read.value = 1
    await ClockCycles(dut.clk, 1)
    dut.read.value = 0
    await ClockCycles(dut.clk, 1)
    await ReadOnly()
    assert dut.empty.value == 1, "FIFO should not be empty after write"
    assert dut.sample_out.value == 0x1234, "Sample out should be 0x1234 after write"
    await ClockCycles(dut.clk, 1)
    assert dut.empty.value == 1, "FIFO should be empty after read"
    for i in range(512):
        dut.write.value = 1
        dut.sample_in.value = i
        await ClockCycles(dut.clk, 1)
        dut.write.value = 0
        await ClockCycles(dut.clk, 1)
    assert dut.full.value == 1, "FIFO should be full after 512 writes"
    assert dut.empty.value == 0, "FIFO should not be empty when full"
    for i in range(512):
        dut.read.value = 1
        await ClockCycles(dut.clk, 1)
        dut.read.value = 0
        await ClockCycles(dut.clk, 1)
        assert dut.sample_out.value == i, f"Sample out should be {i} after read"
    assert dut.empty.value == 1, "FIFO should be empty after 512 reads"
    await ClockCycles(dut.clk, 1)
    dut.sample_in.value = 0x1234
    dut.write.value = 1
    dut.read.value = 1
    await ClockCycles(dut.clk, 4)

def pcm_fifo_runner():
    """PCM FIFO Tester."""
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "pcm_fifo.sv"]
    sources.append(proj_path / "hdl" / "xilinx_true_dual_port_read_first_2_clock_ram.v")
    build_test_args = ["-Wall"]
    parameters = {}
    hdl_toplevel = "pcm_fifo"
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
        test_module="test_pcm_fifo",
        test_args=run_test_args,
        waves=True
    )

if __name__ == "__main__":
    pcm_fifo_runner()