transcript on
if {[file exists work_adpcm_dma_sdram_full]} {
  vdel -lib work_adpcm_dma_sdram_full -all
}
vlib work_adpcm_dma_sdram_full

set rtl_files [list \
  rtl/apb_adpcm_ima.v \
  rtl/apb_audio_dma_master.v \
  rtl/ahb_sdram_slave.v \
  rtl/sdram/efifo_module.v \
  rtl/sdram/altera_sdram_tri_controller.v \
  tb/tb_adpcm_dma_sdram_full_capture.v \
]

eval vlog -work work_adpcm_dma_sdram_full +define+SIMULATION $rtl_files
vsim -c work_adpcm_dma_sdram_full.tb_adpcm_dma_sdram_full_capture -do "run -all; quit -f"
