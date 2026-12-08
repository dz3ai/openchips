read_lef /pdk/libs.ref/sky130_fd_sc_hd/techlef/sky130_fd_sc_hd__nom.tlef
read_lef /pdk/libs.ref/sky130_fd_sc_hd/lef/sky130_fd_sc_hd.lef
read_verilog chip2.v
link_design chip
read_upf -file nosw.upf
puts "READUPF_OK"
write_upf out_nosw.upf
puts "WRITE_OK"
