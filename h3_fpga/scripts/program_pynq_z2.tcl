# Program one PYNQ-Z2 PL device from Vivado Hardware Manager.
#
# Usage:
#   vivado -mode batch -source program_pynq_z2.tcl -tclargs <bitstream> [device-pattern]
#
# The optional device pattern is passed to get_hw_devices, for example
# "xc7z020_1". It is only needed when more than one JTAG device is visible.

if {$argc < 1 || $argc > 2} {
    error "usage: program_pynq_z2.tcl <bitstream> ?device-pattern?"
}

set bitstream [file normalize [lindex $argv 0]]
if {![file exists $bitstream]} {
    error "bitstream does not exist: $bitstream"
}
if {[file extension $bitstream] ne ".bit"} {
    error "expected a .bit file, got: $bitstream"
}

set device_pattern "xc7z020*"
if {$argc == 2} {
    set device_pattern [lindex $argv 1]
}

open_hw_manager
connect_hw_server
open_hw_target

set devices [get_hw_devices $device_pattern]
if {[llength $devices] == 0} {
    close_hw_manager
    error "no JTAG device matches '$device_pattern'; check board power, JTAG USB cable, and Vivado cable driver"
}
if {[llength $devices] > 1} {
    close_hw_manager
    error "multiple JTAG devices match '$device_pattern': $devices; rerun with H3_HW_DEVICE set to the intended device"
}

set device [lindex $devices 0]
current_hw_device $device
refresh_hw_device -update_hw_probes false $device
puts "[format {[H3] Programming device: %s} $device]"
puts "[format {[H3] Bitstream: %s} $bitstream]"
set_property PROGRAM.FILE $bitstream $device
program_hw_devices $device
refresh_hw_device $device
puts "[format {[H3] PROGRAM DONE: %s} $device]"
close_hw_manager
