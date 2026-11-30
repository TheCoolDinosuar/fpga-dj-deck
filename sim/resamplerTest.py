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

'''module resampler (
  input wire clk,
  input wire rst,

  input wire data_valid_in,
  input wire [15:0] pcm_data,
  input wire data_read_forward,

  input wire [7:0] factors [NUMBER_OF_SAMPLES-1:0],
  input wire [7:0] speed_up,
  input wire [7:0] slow_down,

  output logic [15:0] pcm_out,
  output logic data_valid_out,
  output logic data_read_backward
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
    dut.speed_up.value = 5
    dut.slow_down.value = 5

    factors = [32]*63
    for i in range(len(factors)):
        dut.factors[i].value = factors[i]
    for i in range(30):
        dut.data_valid_in.value = 1
        dut.data_read_forward.value = 1
        dut.pcm_data.value = i
        await ClockCycles(dut.clk,1)
        #dut.data_valid_in.value = 0
        #dut.data_read_forward.value = 1
        #await ClockCycles(dut.clk,1)



def is_runner():
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "resampler.sv"]
    sources += [proj_path / "hdl" / "fir.sv"]
    sources += [proj_path / "hdl" / "upsampler.sv"]
    sources += [proj_path / "hdl" / "downsampler.sv"]
    build_test_args = ["-Wall"]
    parameters = {}
    hdl_toplevel = "resampler"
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
