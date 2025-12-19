`timescale 1ns/1ps

// 16-bit Pipelined Wallace Tree Multiplier using 7:3 Compressors
// 32-bit Ladner–Fischer Parallel Prefix Adder

//7:3 Bit Compressor 
module compressor7_3_bit(
    input a,b,c,d,e,f,g,
    output s,c1,c2
);
    wire [2:0] total = a+b+c+d+e+f+g;
    assign s  = total[0];
    assign c1 = total[1];
    assign c2 = total[2];
endmodule

//Vectorized 7:3 Compressor 
module compressor7_3_vec #(
    parameter W = 32
)(
    input  [W-1:0] x0,x1,x2,x3,x4,x5,x6,
    output [W-1:0] out0,out1,out2
);
    genvar i;
    wire [W-1:0] s,c1,c2;
    generate
        for (i=0;i<W;i=i+1) begin : COMP
            compressor7_3_bit u(
                .a(x0[i]), .b(x1[i]), .c(x2[i]),
                .d(x3[i]), .e(x4[i]), .f(x5[i]), .g(x6[i]),
                .s(s[i]), .c1(c1[i]), .c2(c2[i])
            );
        end
    endgenerate
    assign out0 = s;
    assign out1 = {c1[W-2:0],1'b0};
    assign out2 = {c2[W-3:0],2'b00};
endmodule

//3:2 Carry-Save Adder
module csa3_2_vec #(
    parameter W = 32
)(
    input  [W-1:0] x,y,z,
    output [W-1:0] sum,carry
);
    assign sum   = x ^ y ^ z;
    assign carry = ((x & y) | (x & z) | (y & z)) << 1;
endmodule

//32-bit Ladner–Fischer Adder
module ladner_fischer_32(
    input  [31:0] a,
    input  [31:0] b,
    input         cin,
    output [31:0] sum,
    output        cout
);
    // generate and propagate signal
    wire [31:0] g0 = a & b;
    wire [31:0] p0 = a ^ b;

    // Level 1
    wire [31:0] g1,p1;
    genvar i1;
    generate
        for (i1=0;i1<32;i1=i1+1) begin : L1
            if (i1==0) begin
                assign g1[i1] = g0[i1];
                assign p1[i1] = p0[i1];
            end else begin
                assign g1[i1] = g0[i1] | (p0[i1] & g0[i1-1]);
                assign p1[i1] = p0[i1] & p0[i1-1];
            end
        end
    endgenerate

    //Level 2 
    wire [31:0] g2,p2;
    genvar i2;
    generate
        for (i2=0;i2<32;i2=i2+1) begin : L2
            if (i2<2) begin
                assign g2[i2] = g1[i2];
                assign p2[i2] = p1[i2];
            end else begin
                assign g2[i2] = g1[i2] | (p1[i2] & g1[i2-2]);
                assign p2[i2] = p1[i2] & p1[i2-2];
            end
        end
    endgenerate

    //Level 3 
    wire [31:0] g3,p3;
    genvar i3;
    generate
        for (i3=0;i3<32;i3=i3+1) begin : L3
            if (i3<4) begin
                assign g3[i3] = g2[i3];
                assign p3[i3] = p2[i3];
            end else begin
                assign g3[i3] = g2[i3] | (p2[i3] & g2[i3-4]);
                assign p3[i3] = p2[i3] & p2[i3-4];
            end
        end
    endgenerate

    //Level 4
    wire [31:0] g4,p4;
    genvar i4;
    generate
        for (i4=0;i4<32;i4=i4+1) begin : L4
            if (i4<8) begin
                assign g4[i4] = g3[i4];
                assign p4[i4] = p3[i4];
            end else begin
                assign g4[i4] = g3[i4] | (p3[i4] & g3[i4-8]);
                assign p4[i4] = p3[i4] & p3[i4-8];
            end
        end
    endgenerate

    //Level 5
    wire [31:0] g5,p5;
    genvar i5;
    generate
        for (i5=0;i5<32;i5=i5+1) begin : L5
            if (i5<16) begin
                assign g5[i5] = g4[i5];
                assign p5[i5] = p4[i5];
            end else begin
                assign g5[i5] = g4[i5] | (p4[i5] & g4[i5-16]);
                assign p5[i5] = p4[i5] & p4[i5-16];
            end
        end
    endgenerate

    // Carries
    wire [31:0] c_in;
    assign c_in[0] = cin;
    genvar ic;
    generate
        for (ic=1;ic<32;ic=ic+1) begin : CIN
            assign c_in[ic] = g5[ic-1] | (p5[ic-1] & cin);
        end
    endgenerate

    assign sum  = p0 ^ c_in;
    assign cout = g5[31] | (p5[31] & cin);
endmodule

// pipelined multiplier
module wallace_multiplier_LF #(
    parameter N = 16,
    parameter W = 32,
    parameter PIPE_STAGES = 5
)(
    input                  clk,
    input                  rst,
   input                  in_valid,
    input      [N-1:0]     A,
    input      [N-1:0]     B,
    output reg             out_valid,
    output reg [W-1:0]     P
);
    wire [W-1:0] rows [0:N-1];
    genvar r;
    generate
        for (r=0;r<N;r=r+1) begin : PP
            assign rows[r] = (B[r]) ? ({{(W-N){1'b0}},A} << r) : {W{1'b0}};
        end
    endgenerate

    wire [W-1:0] s1_0,s1_1,s1_2;
    wire [W-1:0] s1_3,s1_4,s1_5;
    compressor7_3_vec #(.W(W)) C10 (
        .x0(rows[0]),.x1(rows[1]),.x2(rows[2]),
        .x3(rows[3]),.x4(rows[4]),.x5(rows[5]),.x6(rows[6]),
        .out0(s1_0),.out1(s1_1),.out2(s1_2)
    );
    compressor7_3_vec #(.W(W)) C11 (
        .x0(rows[7]),.x1(rows[8]),.x2(rows[9]),
        .x3(rows[10]),.x4(rows[11]),.x5(rows[12]),.x6(rows[13]),
        .out0(s1_3),.out1(s1_4),.out2(s1_5)
    );

    reg [W-1:0] r1 [0:7];
    reg v1;
    always @(posedge clk) begin
        if (rst) v1 <= 1'b0;
        else begin
            v1 <= in_valid;
            r1[0] <= s1_0; r1[1] <= s1_1; r1[2] <= s1_2;
            r1[3] <= s1_3; r1[4] <= s1_4; r1[5] <= s1_5;
            r1[6] <= rows[14]; r1[7] <= rows[15];
        end
    end

    wire [W-1:0] s2_0,s2_1,s2_2;
    compressor7_3_vec #(.W(W)) C20 (
        .x0(r1[0]),.x1(r1[1]),.x2(r1[2]),
        .x3(r1[3]),.x4(r1[4]),.x5(r1[5]),.x6(r1[6]),
        .out0(s2_0),.out1(s2_1),.out2(s2_2)
    );

    reg [W-1:0] r2 [0:3];
    reg v2;
    always @(posedge clk) begin
        if (rst) v2 <= 1'b0;
        else begin
            v2 <= v1;
            r2[0] <= s2_0; r2[1] <= s2_1; r2[2] <= s2_2; r2[3] <= r1[7];
        end
    end

    wire [W-1:0] s3_sum,s3_carry;
    csa3_2_vec #(.W(W)) CSA (
        .x(r2[0]),.y(r2[1]),.z(r2[2]),
        .sum(s3_sum),.carry(s3_carry)
    );

    reg [W-1:0] r3_a,r3_b;
    reg v3;
    always @(posedge clk) begin
        if (rst) v3 <= 1'b0;
        else begin
            v3 <= v2;
            r3_a <= s3_sum + s3_carry;
            r3_b <= r2[3];
        end
    end

    wire [W-1:0] lf_sum;
    wire lf_cout;
    ladner_fischer_32 LF(
        .a(r3_a),.b(r3_b),.cin(1'b0),
        .sum(lf_sum),.cout(lf_cout)
    );

    always @(posedge clk) begin
        if (rst) begin
            out_valid <= 1'b0;
            P <= {W{1'b0}};
        end else begin
            out_valid <= v3;
            P <= lf_sum;
        end
    end
endmodule