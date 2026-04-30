transcript on
if {[file exists work_i2s_adpcm_dma_sdram]} {
  vdel -lib work_i2s_adpcm_dma_sdram -all
}
vlib work_i2s_adpcm_dma_sdram

set rtl_files [list \
  rtl/apb_i2s_mic.v \
  rtl/apb_adpcm_ima.v \
  rtl/apb_audio_dma_master.v \
  rtl/ahb_sdram_slave.v \
  rtl/sdram/efifo_module.v \
  rtl/sdram/altera_sdram_tri_controller.v \
  tb/tb_i2s_adpcm_dma_sdram_chain.v \
]

eval vlog -work work_i2s_adpcm_dma_sdram +define+SIMULATION $rtl_files
vsim -c work_i2s_adpcm_dma_sdram.tb_i2s_adpcm_dma_sdram_chain -do "run -all; quit -f"
