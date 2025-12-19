`timescale 1ns/1ps
module mult_tb;
  localparam integer N=16;
  localparam integer W=32;
  localparam integer N_RANDOM=200;
  localparam integer DEPTH=4096;

  reg clk=1'b0;
  always #5 clk=~clk;

  reg rst=1'b1;
  reg in_valid;
  reg [N-1:0] A,B;
  wire out_valid;
  wire [W-1:0] P_wallace;
  wire [W-1:0] P_array;

  array_multiplier #(.N(N)) uut_array(
    .A(A),
    .B(B),
    .P(P_array)
  );

  wallace_multiplier_LF #(.N(N),.W(W)) uut_wallace(
    .clk(clk),
    .rst(rst),
    .in_valid(in_valid),
    .A(A),
    .B(B),
    .out_valid(out_valid),
    .P(P_wallace)
  );

  reg [W-1:0] exp_q [0:DEPTH-1];
  reg [W-1:0] arr_q [0:DEPTH-1];
  reg [N-1:0] Aq [0:DEPTH-1];
  reg [N-1:0] Bq [0:DEPTH-1];

  integer wr_ptr,rd_ptr,total,pass,fail,i;

  task automatic push_vec(input [N-1:0] Ai,input [N-1:0] Bi);
  begin
    @(posedge clk);
    A<=Ai;
    B<=Bi;
    in_valid<=1'b1;
    exp_q[wr_ptr]=Ai*Bi;
    Aq[wr_ptr]=Ai;
    Bq[wr_ptr]=Bi;
    #1;
    arr_q[wr_ptr]=P_array;
    wr_ptr=(wr_ptr+1)%DEPTH;
  end
  endtask

  always @(posedge clk) begin
    if (!rst && out_valid) begin
      total=total+1;
      if (P_wallace===exp_q[rd_ptr]) begin
        pass=pass+1;
        $display("PASS A=%h B=%h EXP=%h ACT=%h (Array=%h) @t=%0t",
                 Aq[rd_ptr],Bq[rd_ptr],exp_q[rd_ptr],P_wallace,arr_q[rd_ptr],$time);
      end else begin
        fail=fail+1;
        $display("FAIL A=%h B=%h EXP=%h ACT=%h (Array=%h) @t=%0t",
                 Aq[rd_ptr],Bq[rd_ptr],exp_q[rd_ptr],P_wallace,arr_q[rd_ptr],$time);
      end
      rd_ptr=(rd_ptr+1)%DEPTH;
    end
  end

  initial begin
    for (i=0;i<DEPTH;i=i+1) begin
      exp_q[i]={W{1'b0}};
      arr_q[i]={W{1'b0}};
      Aq[i]={N{1'b0}};
      Bq[i]={N{1'b0}};
    end
    A={N{1'b0}};
    B={N{1'b0}};
    in_valid=1'b0;
    wr_ptr=0;
    rd_ptr=0;
    total=0;
    pass=0;
    fail=0;

    repeat (6) @(posedge clk);
    rst=1'b0;
    @(posedge clk);

    push_vec(16'h0000,16'h0000);
    push_vec(16'h0001,16'h0001);
    push_vec(16'hFFFF,16'h0001);
    push_vec(16'h8000,16'h0002);
    push_vec(16'h7FFF,16'h7FFF);
    push_vec(16'hAAAA,16'h5555);
    push_vec(16'h00FF,16'h00FF);
    push_vec(16'h1234,16'h4321);

    for (i=0;i<N_RANDOM;i=i+1) push_vec($random,$random);

    @(posedge clk);
    in_valid=1'b0;
    A={N{1'b0}};
    B={N{1'b0}};
    repeat (64) @(posedge clk);

    $display("\n---- SUMMARY ---- total=%0d pass=%0d fail=%0d",total,pass,fail);
    $finish;
  end
endmodule