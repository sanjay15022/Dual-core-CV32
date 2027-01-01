module pheri_arbiter(
                    input wire clk,
                    input wire rst,

                    input wire [63:0] AWADDR,
                    input wire [1:0] AWVALID,
                    output reg [1:0] AWREADY,

                    input wire [63:0] WDATA,
                    input wire [7:0] WSTRB,
                    input wire [1:0] WVALID,
                    output reg [1:0] WREADY,

                    input wire [1:0] BREADY,
                    output reg [1:0] BVALID,
                    output reg [3:0] BRESP,

                    input wire [63:0] ARADDR,
                    input wire [1:0] ARVALID,
                    output reg [1:0] ARREADY,

                    output reg [63:0] RDATA,
                    output reg [3:0] RRESP,
                    output reg [1:0] RVALID,
                    input wire [1:0] RREADY                   
                     );