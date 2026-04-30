transcript on
if {[file exists work_spi]} {
  vdel -lib work_spi -all
}
vlib work_spi
vlog -work work_spi rtl/apb_spi_flash.v tb/spi_flash_model.v tb/tb_spi_flash_io.v
vsim -c work_spi.tb_spi_flash_io -do "run 5 ms; quit -f"
