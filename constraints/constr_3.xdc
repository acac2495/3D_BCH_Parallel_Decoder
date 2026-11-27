## ZCU102 constraints for top_zcu102 -> top_interface
## LED / button / reset pins from UG1182 Table 3-33.

## ---------------- Clock: USER_SI570 300 MHz (UG1182 Table 3-13) ----------------
## Goes to GC inputs of HP bank 64, so it can reach the MMCM.
## (CLK_125 is on an HD bank, which has no MMCM/BUFG access -> Place 30 error.)
set_property PACKAGE_PIN AL8  [get_ports USER_SI570_P]
set_property PACKAGE_PIN AL7  [get_ports USER_SI570_N]
set_property IOSTANDARD DIFF_SSTL12 [get_ports {USER_SI570_P USER_SI570_N}]
create_clock -name sys_clk_300 -period 3.333 [get_ports USER_SI570_P]
## The 80 MHz MMCM output is derived automatically.

## ---------------- Reset ----------------
set_property PACKAGE_PIN AM13    [get_ports CPU_RESET]
set_property IOSTANDARD LVCMOS33 [get_ports CPU_RESET]

## ---------------- LEDs ----------------
set_property PACKAGE_PIN AG14 [get_ports {GPIO_LED[0]}]
set_property PACKAGE_PIN AF13 [get_ports {GPIO_LED[1]}]
set_property PACKAGE_PIN AE13 [get_ports {GPIO_LED[2]}]
set_property PACKAGE_PIN AJ14 [get_ports {GPIO_LED[3]}]
set_property PACKAGE_PIN AJ15 [get_ports {GPIO_LED[4]}]
set_property PACKAGE_PIN AH13 [get_ports {GPIO_LED[5]}]
set_property PACKAGE_PIN AH14 [get_ports {GPIO_LED[6]}]
set_property PACKAGE_PIN AL12 [get_ports {GPIO_LED[7]}]
set_property IOSTANDARD LVCMOS33 [get_ports {GPIO_LED[*]}]

## ---------------- done_master -> PMOD0 pin 0 ----------------
## A20 = PMOD0_0 / J55.1 (UG1182 Table 3-31)
set_property PACKAGE_PIN A20     [get_ports done_master]
set_property IOSTANDARD LVCMOS33 [get_ports done_master]

## ---------------- UART RX (PC -> FPGA), CP2108 channel 2 (UG1182 Table 3-16) ----------------
## Net UART2_TXD_O_FPGA_RXD = the FPGA's receive pin. Bank 49 is 3.3 V.
set_property PACKAGE_PIN E13     [get_ports UART_RXD]
set_property IOSTANDARD LVCMOS33 [get_ports UART_RXD]

## ---------------- UART TX -> USB-UART bridge CP2108 channel 2 (UG1182 Table 3-16) ----------------
## Net UART2_RXD_I_FPGA_TXD = the FPGA's transmit pin. Bank 49 is 3.3 V.
set_property PACKAGE_PIN F13     [get_ports UART_TXD]
set_property IOSTANDARD LVCMOS33 [get_ports UART_TXD]

## ---------------- Timing exceptions (async board I/O) ----------------
set_false_path -from [get_ports {CPU_RESET UART_RXD}]
set_false_path -to   [get_ports {GPIO_LED[*] done_master UART_TXD}]

set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
