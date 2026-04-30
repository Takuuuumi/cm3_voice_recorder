transcript on
if {[file exists work_full]} {
  vdel -lib work_full -all
}
vlib work_full

set rtl_files [list \
  ../model/cmsdk_uart_capture_ard.v \
  rtl/core/CORTEXM3INTEGRATIONDS.v \
  rtl/core/cortexm3ds_logic.v \
  rtl/matrix/BusMatrix3x3.v \
  rtl/matrix/BusMatrix4x3.v \
  rtl/matrix/BusMatrix3x3_default_slave.v \
  rtl/matrix/BusMatrix3x3_lite.v \
  rtl/matrix/InputStage.v \
  rtl/matrix/OutputStage.v \
  rtl/matrix/OutputStage4.v \
  rtl/matrix/cmsdk_ahb_bm_decodeSI0.v \
  rtl/matrix/cmsdk_ahb_bm_decodeSI1.v \
  rtl/matrix/cmsdk_ahb_bm_decodeSI2.v \
  rtl/matrix/cmsdk_ahb_bm_decodeSI3.v \
  rtl/matrix/cmsdk_ahb_bm_output_arb.v \
  rtl/matrix/cmsdk_ahb_bm_output_arb4.v \
  rtl/apb/p_beid_interconnect_f0_ahb_to_apb.v \
  rtl/apb/p_beid_interconnect_f0_apb_slave_mux.v \
  rtl/sram/cmsdk_ahb_to_sram.v \
  rtl/sram/cmsdk_fpga_sram.v \
  rtl/sram/m3ds_sram_subsystem_fpga.v \
  rtl/top/fpga_rst_sync.v \
  rtl/top/static_reg.v \
  rtl/top/minimum_top.v \
  rtl/uart/cmsdk_apb_uart.v \
  rtl/apb_i2s_mic.v \
  rtl/apb_adpcm_ima.v \
  rtl/apb_spi_flash.v \
  rtl/apb_audio_dma_master.v \
  rtl/apb_button_ctrl.v \
  rtl/ahb_sdram_slave.v \
  rtl/sdram/efifo_module.v \
  rtl/sdram/altera_sdram_tri_controller.v \
  tb/spi_flash_model.v \
  tb/test_full_flow.v \
]

eval vlog -work work_full +define+SIMULATION $rtl_files

vsim -c work_full.test_full_flow -do "run 260 ms; quit -f"
