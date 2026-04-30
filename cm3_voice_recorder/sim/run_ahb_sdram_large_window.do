transcript on
if {[file exists work_sdram_large_window]} {
  vdel -lib work_sdram_large_window -all
}
vlib work_sdram_large_window

set rtl_files [list \
  rtl/ahb_sdram_slave.v \
  tb/tb_ahb_sdram_large_window.v \
]

eval vlog -work work_sdram_large_window +define+SIMULATION $rtl_files
vsim -c work_sdram_large_window.tb_ahb_sdram_large_window -do "run -all; quit -f"
