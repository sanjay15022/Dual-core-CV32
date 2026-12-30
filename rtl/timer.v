module timer(
    input wire clk,
    input wire rst,
////////////////// axi lite ports ////////////////////
    input wire [31:0] AWADDR,
    input wire AWVALID,
    output reg AWREADY,

    input wire [31:0] WDATA,
    input wire [3:0] WSTRB,
    input wire WVALID,
    output reg WREADY,

    input wire BREADY,
    output reg BVALID,
    output reg [1:0] BRESP,

    input wire [31:0] ARADDR,
    input wire ARVALID,
    output reg ARREADY,

    output reg [31:0] RDATA,
    output reg [1:0] RRESP,
    output reg RVALID,
    input wire RREADY,

    output reg irq

);

localparam [1:0] IDEL = 2'b00,
                 S_WRESP = 2'b01,
                 S_RRESP = 2'b10; 

reg [1:0] current_state,nxt_state;

reg [1:0] CTRL;         //0x40020000
reg [31:0] COUNT;       //0x40020004
reg [31:0] COMPARE;     //0x40020008
reg STATUS;             //0x4002000c

always @(*) begin
    
    AWREADY = 1'b0;
    WREADY = 1'b0;
    BVALID = 1'b0;
    ARREADY =1'b0;
    RVALID = 1'b0;

    BRESP = 2'b00;
    RRESP = 2'b00;

    irq = STATUS && CTRL[1];
    
    nxt_state = current_state;

    case(current_state) 
        IDEL: begin
            if(AWVALID && WVALID) begin
                nxt_state = S_WRESP;
                AWREADY = 1'b1;
                WREADY = 1'b1;
            end
            else if(ARVALID)begin
                ARREADY = 1'b1;
                nxt_state = S_RRESP;
            end
        end

        S_WRESP: begin
            BVALID = 1'b1;
            BRESP = 2'b00;
            if(BREADY) nxt_state = IDEL;
        end

        S_RRESP: begin
            RVALID = 1'b1;
            RRESP = 2'b00;
            if(RREADY) nxt_state = IDEL;
        end

    endcase
end

always @(posedge clk or negedge rst) begin
    if(!rst) begin
        current_state <= IDEL;
        CTRL <= 2'b0;
        COUNT <= 32'b0;
        COMPARE <= 32'b0;
        STATUS <= 1'b0;
    end
    else begin 
        
        current_state <= nxt_state;
        ////////////////////write in the reg ////////////////
        if(current_state == IDEL) begin

                if(AWVALID && WVALID) begin           

                    if(AWADDR == 32'h40020004)begin // for COUNT 
                        if(CTRL[0]==0) COUNT <= WDATA; // I CAN CHANGE ONLY WHEN the timer is stoped
                    end 
                    if(AWADDR == 32'h40020008)begin // for COMPARE
                        if(CTRL[0]==0) COMPARE <= WDATA; // I CAN CHANGE ONLY WHEN the timer is stoped
                    end 
                    if(AWADDR == 32'h4002000c) begin// for STATUS
                        if(WDATA[0] && STATUS) STATUS <= 1'b0; // core can never make it 1, it can only make it zero if status is 1
                    end
                    if(AWADDR == 32'h40020000) begin // for CTRL
                        if(!WDATA[0]) CTRL <= 2'b0; // i can stop it any time 
                        if(!STATUS && WDATA[0]) CTRL <= WDATA[1:0]; // i can start it only when status is not zero , i.e core has responded to the irq the timer has send
                    end        
                end

                if(ARVALID) begin
                    if(ARADDR == 32'h40020000) RDATA <= {30'b0,CTRL}; 
                    if(ARADDR == 32'h40020004) RDATA <= COUNT;
                    if(ARADDR == 32'h40020008) RDATA <= COMPARE;
                    if(ARADDR == 32'h4002000c) RDATA <= {31'b0,STATUS};
                end
            end

        if(CTRL[0]) begin
            COUNT<=COUNT+1;
            if(COUNT==COMPARE && COMPARE != 32'b0) begin
                CTRL[0] <= 1'b0;
                STATUS <= 1'b1;
                COUNT <= 32'b0;
            end

        end
    end
end
endmodule 
