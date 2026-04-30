transcript on
if {[file exists work_periph]} {
  vdel -lib work_periph -all
}
vlib work_periph

set rtl_files [list \
  rtl/apb_i2s_mic.v \
  rtl/apb_adpcm_ima.v \
  rtl/apb_spi_flash.v \
  tb/tb_voice_peripherals.v \
]

eval vlog -work work_periph $rtl_files
vsim -c work_periph.tb_voice_peripherals -do "run -all; quit -f"
