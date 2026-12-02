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

'''module upsampler (
  input wire clk,
  input wire rst,

  input wire data_valid_in,
  input wire [15:0] pcm_data,
  input wire data_read_forward,

  input wire [10:0] total,

  output logic pcm_out [15:0],
  output logic data_valid_out,
  output logic data_read_backward,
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

    factors = [64]*63
    dut.speed_up1.value = 4
    dut.slow_down1.value = 5

    dut.lowScale1.value = 1
    dut.midScale1.value = 1
    dut.highScale1.value = 1


    dut.speed_up2.value = 4
    dut.slow_down2.value = 5
    
    dut.lowScale2.value = 1
    dut.midScale2.value = 1
    dut.highScale2.value = 1

    dut.echo1.value =1
    dut.echo2.value =1

    dut.track1Weight.value = 1
    dut.track2Weight.value = 1

    for i in range(len(factors)):
        dut.factors1[i].value = factors[i]
        dut.factors2[i].value = factors[i]
    for i in range(100):
        dut.data_valid_in1.value = 1
        dut.data_valid_in2.value = 1

        dut.data_read_forward.value = 1
        dut.pcm_data1.value = i
        dut.pcm_data2.value = i
        await ClockCycles(dut.clk,1)
        #dut.data_valid_in.value = 0
        #dut.data_read_forward.value = 1
        #await ClockCycles(dut.clk,1)
'''

module twoTrack #(
    parameter FIR_SAMPLE_WIDTH = 63
)(
  input wire clk,
  input wire rst,
  
  //Both Tracks PCM
  input wire data_valid_in1,
  input wire [15:0] pcm_data1,

  input wire data_valid_in2,
  input wire [15:0] pcm_data2,


  input wire data_read_forward, //MIC ready signal

  //Factors
  input wire signed [15:0] factors1 [FIR_SAMPLE_WIDTH-1:0],
  input wire [7:0] speed_up1,
  input wire [7:0] slow_down1,

  input wire signed [15:0] factors2 [FIR_SAMPLE_WIDTH-1:0],
  input wire [7:0] speed_up2,
  input wire [7:0] slow_down2,

  //BandEqualizer inputs
  input wire [7:0] lowScale1,
  input wire [7:0] midScale1,
  input wire [7:0] highScale1,

  input wire [7:0] lowScale2,
  input wire [7:0] midScale2,
  input wire [7:0] highScale2,

  //Echo inputs
  input wire echo1,
  input wire echo2,

  //Mixing Weights
  input wire track1Weight,
  input wire track2Weight,

  input wire signed [15:0] factors2 [FIR_SAMPLE_WIDTH-1:0],
  input wire [7:0] speed_up2,
  input wire [7:0] slow_down2,

  output logic [15:0] pcm_out,
  output logic data_valid_out,
  output logic data_read_backward1,
  output logic data_read_backward2
);

'''


def is_runner():
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / "twoTrack.sv"]
    sources += [proj_path / "hdl" / "audioPipeline.sv"]
    sources += [proj_path / "hdl" / "fir.sv"]
    sources += [proj_path / "hdl" / "bandEqualizer.sv"]
    sources += [proj_path / "hdl" / "downsampler.sv"]
    sources += [proj_path / "hdl" / "iir_echo.sv"]
    sources += [proj_path / "hdl" / "resampler.sv"]
    sources += [proj_path / "hdl" / "spi_con.sv"]
    sources += [proj_path / "hdl" / "top_level.sv"]
    sources += [proj_path / "hdl" / "upsampler.sv"]
    sources += [proj_path / "hdl" / "xilinx_true_dual_port_read_first_2_clock_ram.v"]
    build_test_args = ["-Wall"]
    parameters = {}
    hdl_toplevel = "twoTrack"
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


