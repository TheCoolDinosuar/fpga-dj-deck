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

aLis = []
for i in range(60):
    if (i>>1) % 2 == 1:
        aLis.append(1)
    else:
        aLis.append(0)




@cocotb.test()
async def test_b(dut):
    """cocotb test for image_sprite"""
    dut._log.info("Starting...")
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    dut.rst.value = 0
    await ClockCycles(dut.clk,1)
    dut.rst.value = 1
    await ClockCycles(dut.clk,1)
    dut.rst.value = 0
    for i in range(55):

        dut.a.value = aLis[i+1]
        dut.b.value = aLis[i]
        await ClockCycles(dut.clk,1)
        #dut.data_valid_in.value = 0
        #dut.data_read_forward.value = 1
        #await ClockCycles(dut.clk,1)



def is_runner():
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "rotary_decoders" / "rotary_velocity_decoder.sv"]
    build_test_args = ["-Wall"]
    parameters = {'NUM_CYCLES' : 30}
    hdl_toplevel = "rotary_velocity_decoder"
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
        test_module=test_file,
        test_args=run_test_args,
        waves=True
    )

if __name__ == "__main__":
    is_runner()
