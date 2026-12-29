module tcdm_bank(
    input  wire        clk,
    input  wire        rst,  //active low 
    
    input  wire        req,
    input  wire [31:0] addr,
    input  wire        we,
    input  wire [3:0]  be,
    input  wire [31:0] wdata,

    output wire        gnt,
    output reg         rvalid,
    output reg  [31:0] rdata
);

parameter DEPTH = 4096;

localparam ADDR_W = $clog2(DEPTH);

reg [31:0] bank [0:DEPTH-1];

wire [ADDR_W-1:0] row = addr[ADDR_W+3:4];

assign gnt = req;

integer k;
always @(posedge clk) begin
    if (req && rst) begin
        if (we) begin
            for (k = 0; k < 4; k = k + 1)
                if (be[k]) bank[row][8*k +: 8] <= wdata[8*k +: 8];
        end
        else begin
            rdata <= bank[row];
        end
    end
end

always @(posedge clk or negedge rst) begin
    if (!rst) rvalid <= 1'b0;
    else      rvalid <= req;
end

endmodule