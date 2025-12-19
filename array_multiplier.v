`timescale 1ns/1ps
module array_multiplier#(parameter N=16)(
  input [N-1:0]A,
  input [N-1:0]B,
  output reg [2*N-1:0]P
);
  integer i;
  reg [2*N-1:0] acc;
  always @* begin
    acc={2*N{1'b0}};
    for(i=0;i<N;i=i+1)
      if(B[i]) acc=acc+({{N{1'b0}},A}<<i);
    P=acc;
  end
endmodule