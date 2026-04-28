read_libs /home/install/FOUNDRY/digital/90nm/dig/lib/slow.lib
read_hdl axi_top.v axi_master.v axi_slave.v
elaborate
read_sdc constraints.sdc

syn_generic
syn_map
syn_opt

write_hdl > axi_netlist_without.v
write_sdc  > output_constraints.sdc

gui_show

report timing > axi_timing.rpt
report power > axi_power.rpt
report area > axi_cell.rpt
report gates > axi_gates.rpt
