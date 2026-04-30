set_time_format -unit ns -decimal_places 3

create_clock -name {CLK_50M} -period 20.000 [get_ports {MAX10_CLK1_50}]
create_clock -name {SWDCLK} -period 100.000 [get_ports {GPIO[0]}]
create_generated_clock -name {SOC_CLK_25M} -source [get_ports {MAX10_CLK1_50}] -divide_by 2 [get_registers {soc_clk}]

derive_clock_uncertainty

set_clock_groups -asynchronous \
  -group {SWDCLK} \
  -group {CLK_50M SOC_CLK_25M}

set_false_path -from [get_ports {KEY[*]}]
set_false_path -from [get_ports {GPIO[3]}]
set_false_path -from [get_ports {GPIO[6]}]
set_false_path -from [get_ports {GPIO[10]}]
set_false_path -from [get_ports {GPIO[14]}]
