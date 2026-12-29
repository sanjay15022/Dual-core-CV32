module instr_mem(
    input wire clk,
    input wire rst,

    input wire [1:0] req,
    input wire [63:0] addr,
    
    output wire [1:0] gnt,
    output wire [1:0] rvalid,
    output wire [63:0] rdata
    );


bank_instr #(.BANK_ID(0)) bank0(.clk(clk),
                 .rst(rst),
                 .gnt(gnt[0]),
                 .req(req[0]),
                 .addr(addr[0*32+:32]),
                 .rvalid(rvalid[0]),
                 .rdata(rdata[0*32+:32])
                 );

bank_instr #(.BANK_ID(1)) bank1(.clk(clk),
                 .rst(rst),
                 .gnt(gnt[1]),
                 .req(req[1]),
                 .addr(addr[1*32+:32]),
                 .rvalid(rvalid[1]),
                 .rdata(rdata[1*32+:32])
                 );

endmodule
