transcript on
if {[file exists work_dma_sdram_large_window]} {
  vdel -lib work_dma_sdram_large_window -all
}
vlib work_dma_sdram_large_window

set rtl_files [list \
  rtl/apb_audio_dma_master.v \
  rtl/ahb_sdram_slave.v \
  tb/tb_dma_sdram_large_window.v \
]

eval vlog -work work_dma_sdram_large_window +define+SIMULATION $rtl_files
vsim -c work_dma_sdram_large_window.tb_dma_sdram_large_window -do "run -all; quit -f"
