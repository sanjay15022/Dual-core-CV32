module bank_instr(
    input wire clk,
    input wire rst,

    input wire req,
    output reg gnt,
    input wire [31:0] addr,

    output reg rvalid ,
    output reg [31:0] rdata
   );

parameter BANK_ID = 0;

localparam DEPTH = 512 ;

localparam AWW_C = $clog2(DEPTH) ;

reg [31:0] bank [0:DEPTH-1];


///////////////////////////////////////////////////
reg [31:0] full [0:2*DEPTH-1];
integer i;
initial begin
    $readmemh("program.hex", full);
    for (i = 0; i < DEPTH; i = i + 1)
        bank[i] = full[2*i + BANK_ID];
end
///////////////////////////////////////////////////

always @(*) begin
    if(req) gnt = 1;
    else gnt = 0;
end
always @(posedge clk or negedge rst) begin
    
    if(!rst) begin
        rvalid<=1'b0;        
    end

    else begin
        rvalid<=1'b0;
    if(req && gnt) begin
        rdata <= bank[addr[AWW_C+2:3]];
        rvalid <=1'b1;
    end
    end
end
endmodule