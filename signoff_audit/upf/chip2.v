module chip(input wire A, input wire B, output wire Y);
  sky130_fd_sc_hd__buf_1 u_buf (.A(A), .X(Y));
endmodule
