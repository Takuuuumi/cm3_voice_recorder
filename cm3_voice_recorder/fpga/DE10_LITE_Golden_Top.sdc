set_time_format -unit ns -decimal_places 3

# Board reference clock
create_clock -name {CLK_50M} -period 20.000 [get_ports {MAX10_CLK1_50}]

# The top-level wrapper divides the 50 MHz board clock by 4 with soc_clk_div[1].
create_generated_clock -name {SOC_CLK_12P5M} \
  -source [get_ports {MAX10_CLK1_50}] \
  -divide_by 4 \
  [get_registers {soc_clk_div[1]}]

# SWD is an external asynchronous debug clock domain.
create_clock -name {SWDCLK_DBG} -period 100.000 [get_ports {GPIO[0]}]

derive_clock_uncertainty
set_clock_groups -asynchronous \
  -group [get_clocks {CLK_50M SOC_CLK_12P5M}] \
  -group [get_clocks {SWDCLK_DBG}]

# Asynchronous control/debug ports are not timing-closed in this design.
set_false_path -from [get_ports {KEY[1]}]
set_false_path -from [get_ports {GPIO[6]}]
