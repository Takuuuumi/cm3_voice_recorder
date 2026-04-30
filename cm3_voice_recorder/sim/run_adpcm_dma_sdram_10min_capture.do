transcript on
if {[file exists work_adpcm_dma_sdram_10min]} {
  vdel -lib work_adpcm_dma_sdram_10min -all
}
vlib work_adpcm_dma_sdram_10min

set rtl_files [list \
  rtl/apb_adpcm_ima.v \
  rtl/apb_audio_dma_master.v \
  rtl/ahb_sdram_slave.v \
  rtl/sdram/efifo_module.v \
  rtl/sdram/altera_sdram_tri_controller.v \
  tb/tb_adpcm_dma_sdram_full_capture.v \
]

eval vlog -work work_adpcm_dma_sdram_10min +define+SIMULATION +define+TEN_MIN_CAPTURE $rtl_files
vsim -c work_adpcm_dma_sdram_10min.tb_adpcm_dma_sdram_full_capture -do "run -all; quit -f"
