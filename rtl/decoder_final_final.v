module decoder(
    input wire clk,
    input wire rst,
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

localparam [1:0] IDEL = 2'b00,
                 WAIT_DMEM = 2'b01,
                 WAIT_BRIDGE = 2'b10;

reg [1:0] current_state,nxt_state;


always @(posedge clk or negedge rst) begin
    if(!rst) begin
       current_state<=IDEL; 
    end

    else begin
        current_state<=nxt_state;
    end
end

always @(*) begin

    dmem_req = 0;
    gnt =0;
    bridge_req =0;
    rvalid =0;
    rdata=0;

    case(current_state)

        WAIT_DMEM: begin
            if(dmem_rvalid) begin
                rvalid = dmem_rvalid;
                rdata = dmem_rdata;
                nxt_state = IDEL;
            end
            else nxt_state  = current_state;
        end

        WAIT_BRIDGE: begin
            if(bridge_rvalid)begin
                rvalid = bridge_rvalid;
                rdata = bridge_rdata;
                nxt_state = IDEL;
            end
            else nxt_state = current_state;
        end

        default: nxt_state = IDEL;
    endcase

        if(req && (current_state == IDEL || rvalid)) begin
        if(addr[31:16] == 16'h0000) begin
            dmem_req = req;
            gnt      = dmem_gnt;
            if(gnt) nxt_state = WAIT_DMEM;
        end
        else begin
            bridge_req = req;
            gnt        = bridge_gnt;
            if(gnt) nxt_state = WAIT_BRIDGE;
        end
    end

end

endmodule