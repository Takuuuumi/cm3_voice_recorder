transcript on
if {[file exists work_dma_sdram]} {
  vdel -lib work_dma_sdram -all
}
vlib work_dma_sdram

set rtl_files [list \
  rtl/apb_audio_dma_master.v \
  rtl/ahb_sdram_slave.v \
  rtl/sdram/efifo_module.v \
  rtl/sdram/altera_sdram_tri_controller.v \
  tb/tb_dma_sdram_byte_path.v \
]

eval vlog -work work_dma_sdram +define+SIMULATION $rtl_files
vsim -c work_dma_sdram.tb_dma_sdram_byte_path -do "run -all; quit -f"
