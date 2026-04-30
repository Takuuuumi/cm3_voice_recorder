transcript on
if {[file exists work_busmatrix_sdram_window]} {
  vdel -lib work_busmatrix_sdram_window -all
}
vlib work_busmatrix_sdram_window

set rtl_files [list \
  rtl/matrix/BusMatrix3x3_default_slave.v \
  rtl/matrix/cmsdk_ahb_bm_decodeSI0.v \
  rtl/matrix/cmsdk_ahb_bm_decodeSI1.v \
  rtl/matrix/cmsdk_ahb_bm_decodeSI2.v \
  rtl/matrix/cmsdk_ahb_bm_decodeSI3.v \
  tb/tb_busmatrix_sdram_window.v \
]

eval vlog -work work_busmatrix_sdram_window $rtl_files
vsim -c work_busmatrix_sdram_window.tb_busmatrix_sdram_window -do "run -all; quit -f"
