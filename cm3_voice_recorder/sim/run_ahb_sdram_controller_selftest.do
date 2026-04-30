transcript on
if {[file exists work_sdram_controller_selftest]} {
  vdel -lib work_sdram_controller_selftest -all
}
vlib work_sdram_controller_selftest

set rtl_files [list \
  rtl/sdram/efifo_module.v \
  rtl/sdram/altera_sdram_tri_controller.v \
  rtl/ahb_sdram_slave.v \
  tb/tb_ahb_sdram_controller_selftest.v \
]

eval vlog -work work_sdram_controller_selftest $rtl_files
vsim -c work_sdram_controller_selftest.tb_ahb_sdram_controller_selftest -do "run -all; quit -f"
