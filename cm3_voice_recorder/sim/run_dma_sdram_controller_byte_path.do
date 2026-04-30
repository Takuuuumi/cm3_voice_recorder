transcript on
if {[file exists work_dma_sdram_controller]} {
  vdel -lib work_dma_sdram_controller -all
}
vlib work_dma_sdram_controller

set rtl_files [list \
  rtl/apb_audio_dma_master.v \
  rtl/sdram/efifo_module.v \
  rtl/sdram/altera_sdram_tri_controller.v \
  rtl/ahb_sdram_slave.v \
  tb/tb_dma_sdram_controller_byte_path.v \
]

eval vlog -work work_dma_sdram_controller $rtl_files
vsim -c work_dma_sdram_controller.tb_dma_sdram_controller_byte_path -do "run -all; quit -f"
