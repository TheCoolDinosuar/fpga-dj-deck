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

async def send_byte(dut, byte):
    """Send a byte to the DUT."""
    for i in range(8):
        await FallingEdge(dut.dclk)
        dut.cipo.value = (byte >> (7-i)) & 1

@cocotb.test()
async def test_zero_input(dut):
    """cocotb test for i2s_controller"""
    dut._log.info("Starting...")
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    dut.rst.value = 1
    dut.cipo.value = 0
    await ClockCycles(dut.clk,3)
    dut.rst.value = 0
    await ClockCycles(dut.clk, 250*80)
    await ClockCycles(dut.clk, 191)
    await RisingEdge(dut.byte_ready)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0x01)
    await ClockCycles(dut.clk, 192)
    await RisingEdge(dut.byte_ready)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0x01)
    await send_byte(dut, 0x00)
    await send_byte(dut, 0x00)
    await send_byte(dut, 0x01)
    await send_byte(dut, 0xAA)
    await ClockCycles(dut.clk, 192)
    await RisingEdge(dut.byte_ready)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0x01)
    await ClockCycles(dut.clk, 192)
    await RisingEdge(dut.byte_ready)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0x01)
    await ClockCycles(dut.clk, 192)
    await RisingEdge(dut.byte_ready)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0x01)
    await ClockCycles(dut.clk, 192)
    await RisingEdge(dut.byte_ready)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0xFF)
    await send_byte(dut, 0x00)
    await ClockCycles(dut.clk, 100)

    
    

def sd_controller_runner():
    """SD Controller Tester."""
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "sd" /"sd_controller.sv"]
    sources.append(proj_path / "hdl" / "sd" /"spi_controller.sv")
    build_test_args = ["-Wall"]
    parameters = {}
    hdl_toplevel = "sd_controller"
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
        test_module="test_sd_controller",
        test_args=run_test_args,
        waves=True
    )

if __name__ == "__main__":
    sd_controller_runner()