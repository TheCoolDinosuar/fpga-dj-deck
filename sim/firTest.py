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

'''module fir #(
    parameter NUMBER_OF_SAMPLES = 63
) (
  input wire clk,
  input wire rst,

  input wire data_valid_in,
  input wire [15:0] pcm_data,
  input wire data_read_forward,

  input wire signed [15:0] factors [NUMBER_OF_SAMPLES-1:0],

  output logic [15:0] pcm_out,
  output logic data_valid_out,
  output logic data_read_backward
);
);'''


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

    factors = [64, 64, 64, 64]
    for i in range(len(factors)):
        dut.factors[i].value = factors[i]
    dut.pcm_data.value = 0

    
    dut.data_valid_in.value = 1
    dut.data_read_forward.value = 1
    for i in range(1,30):
        while dut.data_read_backward.value == 0:
            await ClockCycles(dut.clk,1)
        dut.pcm_data.value = i
        await ClockCycles(dut.clk,1)



def is_runner():
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "audio" / "fir.sv"]
    build_test_args = ["-Wall"]
    parameters = {'NUMBER_OF_SAMPLES' : 4}
    hdl_toplevel = "fir"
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
