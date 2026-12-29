module decoder(
///////////////// core /////////////
    input wire  req,
    input wire [31:0] addr,
    output reg gnt,
    output reg [31:0] rdata,
    output reg rvalid,

/////////////////// bridge and dmem //////////////
    input wire dmem_gnt,
    input wire dmem_rvalid,
    input wire [31:0] dmem_rdata,
    output reg dmem_req,

    input wire bridge_gnt,
    input wire bridge_rvalid,
    input wire [31:0] bridge_rdata,
    output reg bridge_req
);

always @(*) begin
    if(addr[31:16] == 16'h0000) begin
        dmem_req = req;
        gnt = dmem_gnt;
        rdata = dmem_rdata;
        rvalid = dmem_rvalid;
    end

    else begin
        bridge_req = req;
        gnt = bridge_gnt;
        rdata = bridge_rdata;
        rvalid = bridge_rvalid;
    end
end

endmodule
