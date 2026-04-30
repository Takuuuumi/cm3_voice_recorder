transcript on
if {[file exists work_sdram_real]} {
  vdel -lib work_sdram_real -all
}
vlib work_sdram_real

set rtl_files [list \
  rtl/sdram/efifo_module.v \
  rtl/sdram/altera_sdram_tri_controller.v \
  rtl/ahb_sdram_slave.v \
  tb/tb_ahb_sdram_real_dq_read.v \
]

eval vlog -work work_sdram_real $rtl_files
vsim -c work_sdram_real.tb_ahb_sdram_real_dq_read -do "run -all; quit -f"
