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
    await FallingEdge(dut.dclk)
    for i in range(8):
        dut.cipo.value = (byte >> (7-i)) & 1
        await FallingEdge(dut.dclk)

@cocotb.test()
async def test_zero_input(dut):
    """cocotb test for i2s_controller"""
    dut._log.info("Starting...")
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    dut.rst.value = 1
    dut.cipo.value = 0
    await ClockCycles(dut.clk,3)
    dut.rst.value = 0
    dut.trigger.value = 1
    await ClockCycles(dut.clk, 1)
    dut.cs_in.value = 0
    dut.dclk_en.value = 1
    dut.syncing.value = 1
    dut.data_in.value = 0xAAAA_AAAA_AAAA
    await ClockCycles(dut.clk, 320)
    send_byte(dut, 0xFF)
    await ClockCycles(dut.clk, 10000)
    

def spi_controller_runner():
    """SPI Controller Tester."""
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "sd" /"spi_controller.sv"]
    build_test_args = ["-Wall"]
    parameters = {"CMD_WIDTH": 48, "DATA_CLK_PERIOD": 4}
    hdl_toplevel = "spi_con"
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
        test_module="test_spi_controller",
        test_args=run_test_args,
        waves=True
    )

if __name__ == "__main__":
    spi_controller_runner()