transcript on
if {[file exists work_button]} {
  vdel -lib work_button -all
}
vlib work_button
vlog -work work_button rtl/apb_button_ctrl.v tb/tb_apb_button_ctrl.v
vsim -c work_button.tb_apb_button_ctrl -do "run 2 us; quit -f"
