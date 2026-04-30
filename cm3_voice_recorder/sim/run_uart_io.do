transcript on
if {[file exists work_uart]} {
  vdel -lib work_uart -all
}
vlib work_uart
vlog -work work_uart rtl/uart/cmsdk_apb_uart.v tb/tb_uart_io.v
vsim -c work_uart.tb_uart_io -do "run 10 ms; quit -f"
