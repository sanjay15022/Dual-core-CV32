module tcdm(
    input wire clk,
    input wire rst,
    input wire [3:0] req,
    input wire [127:0] addr,
    input wire [3:0] we,
    input wire [15:0] be,
    input wire [127:0] wdata,

    output wire [3:0] gnt,
    output wire [3:0] rvalid,
    output wire [127:0] rdata
);



tcdm_bank bank0(.clk(clk) ,
                .rst(rst) ,
                .req(req[0]),
                .addr(addr[0*32+:32]) ,
                .we(we[0]) ,
                .be(be[3:0]),
                .wdata(wdata[0*32+:32]),
                .gnt(gnt[0]),
                .rvalid(rvalid[0]),
                .rdata(rdata[0*32+:32]));

tcdm_bank bank1(.clk(clk) ,
                .rst(rst) ,
                .req(req[1]),
                .addr(addr[1*32+:32]) ,
                .we(we[1]) ,
                .be(be[7:4]),
                .wdata(wdata[1*32+:32]),
                .gnt(gnt[1]),
                .rvalid(rvalid[1]),
                .rdata(rdata[1*32+:32]));

tcdm_bank bank2(.clk(clk) ,
                .rst(rst) ,
                .req(req[2]),
                .addr(addr[2*32+:32]) ,
                .we(we[2]) ,
                .be(be[11:8]),
                .wdata(wdata[2*32+:32]),
                .gnt(gnt[2]),
                .rvalid(rvalid[2]),
                .rdata(rdata[2*32+:32]));

tcdm_bank bank3(.clk(clk) ,
                .rst(rst) ,
                .req(req[3]),
                .addr(addr[3*32+:32]) ,
                .we(we[3]) ,
                .be(be[15:12]),
                .wdata(wdata[3*32+:32]),
                .gnt(gnt[3]),
                .rvalid(rvalid[3]),
                .rdata(rdata[3*32+:32]));

endmodule
