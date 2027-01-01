module pheri_decoder(
    input wire clk,
    input wire rst,
///////////FROM AND TO THE CORE/////////////    
    input wire [31:0] AWADDR,
    input wire AWVALID,
    output reg  AWREADY,

    input wire [31:0] WDATA,
    input wire [3:0] WSTRB,
    input wire  WVALID,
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
///////////////FROM AND TO THE PHERIPHERALS//////////
///////////////// CO_PRO + UART +TIMER //////////////
    output reg [95:0] AWADDR_P,
    output reg [2:0] AWVALID_P,
    input wire [2:0] AWREADY_P,

    output reg [95:0] WDATA_P,
    output reg [11:0] WSTRB_P,
    output reg [2:0] WVALID_P,
    input wire [2:0] WREADY_P,

    output reg [2:0] BREADY_P,
    input wire [2:0] BVALID_P,
    input wire [5:0] BRESP_P,

    output reg [95:0] ARADDR_P,
    output reg [2:0] ARVALID_P,
    input wire [2:0] ARREADY_P,

    input wire [95:0] RDATA_P,
    input wire [5:0] RRESP_P,
    input wire [2:0] RVALID_P,
    output reg [2:0] RREADY_P
);

// so states r idel, wait for resp from CO_PRO,UART,TIMER, SO 4 STATES

localparam [1:0] IDEL = 2'b00,
                 RESP = 2'b01;

reg [1:0] current_state,nxt_state;

reg [3:0] r_or_w; // 1 for write 0 for read// COPRO,UART,TIMER
reg [3:0] R_OR_W;
reg AW_C , W_C; // using coz aw and w ready may or maynot come at same time 

always @(posedge clk or negedge rst) begin
    if(!rst) begin
        current_state <= IDEL;
        R_OR_W <= 4'b0000;
        AW_C <= 1'b0;
        W_C <= 1'b0;
    end
    else begin
        current_state <= nxt_state;
        if(current_state == IDEL) R_OR_W <= r_or_w;

        if(AWREADY) AW_C <= AWREADY;
        if(WREADY) W_C <= WREADY;

        if(current_state == RESP) begin
            AW_C <= 1'b0;
            W_C <= 1'b0;
        end

    end
end

always @(*) begin

    nxt_state = current_state;
    r_or_w = 4'b0000;
    // to the core
    AWREADY = 1'b0;
    WREADY  = 1'b0;
    BVALID  = 1'b0;
    BRESP   = 2'b00;
    ARREADY = 1'b0;
    RDATA   = 32'b0;
    RRESP   = 2'b00;
    RVALID  = 1'b0;

    // to the peripherals
    AWADDR_P  = 96'b0;
    AWVALID_P = 3'b0;
    WDATA_P   = 96'b0;
    WSTRB_P   = 12'b0;
    WVALID_P  = 3'b0;
    BREADY_P  = 3'b0;
    ARADDR_P  = 96'b0;
    ARVALID_P = 3'b0;
    RREADY_P  = 3'b0;

    case(current_state)

        IDEL: begin
            /* the reason for not useing and here is bcoz if the co_pro valdidates awvalid first then in the nxt 
            clk the condition becomes false coz awvalid will be dropped */ 
            if(AWVALID || WVALID) begin //FOR WRITE means 1
                r_or_w[3] =1'b1;
                case(AWADDR[31:16])

                    16'h4000: begin // CO_PRO
                        AWADDR_P[95:64] = AWADDR;
                        AWVALID_P[2] = AWVALID;

                        AWREADY = AWREADY_P[2];

                        WDATA_P[95:64] = WDATA;
                        WSTRB_P[11:8] = WSTRB;
                        WVALID_P[2] = WVALID;

                        WREADY = WREADY_P[2];

                        r_or_w[2:0] = 3'b100;
                        if( (AW_C || AWREADY_P[2]) && (W_C || WREADY_P[2]) ) nxt_state = RESP;
                        else nxt_state = current_state;
                    end

                    16'h4001: begin //UART
                        AWADDR_P[63:32] = AWADDR;
                        AWVALID_P[1] = AWVALID;

                        AWREADY = AWREADY_P[1];

                        WDATA_P[63:32] = WDATA;
                        WSTRB_P[7:4] = WSTRB;
                        WVALID_P[1] = WVALID;

                        WREADY = WREADY_P[1];

                        r_or_w[2:0] = 3'b010;
                        if( (AW_C || AWREADY_P[1]) && (W_C || WREADY_P[1]) ) nxt_state = RESP;
                        else nxt_state = current_state;
                    end

                    16'h4002: begin //TIMER

                        AWADDR_P[31:0] = AWADDR;
                        AWVALID_P[0] = AWVALID;

                        AWREADY = AWREADY_P[0];

                        WDATA_P[31:0] = WDATA;
                        WSTRB_P[3:0] = WSTRB;
                        WVALID_P[0] = WVALID;

                        WREADY = WREADY_P[0];

                        r_or_w[2:0] = 3'b001;
                        if( (AW_C || AWREADY_P[0]) && (W_C || WREADY_P[0]) ) nxt_state = RESP;
                        else nxt_state = current_state;
                end

                default: begin // this condition happens when the core sends an unknown add
                    AWREADY = 1'b1;
                    WREADY = 1'b1;
                    nxt_state = RESP;
                    r_or_w[2:0] = 3'b000;
                end

                endcase
            end

            if(ARVALID) begin //FOR READ means 0

                r_or_w[3] =1'b0;
                case(ARADDR[31:16])
                16'h4000: begin // CO_PRO
                    ARADDR_P[95:64] = ARADDR;
                    ARVALID_P[2] = ARVALID;

                    ARREADY = ARREADY_P[2];
                    r_or_w[2:0] = 3'b011;

                    if(ARREADY_P[2]) nxt_state = RESP;
                    else nxt_state = current_state;;
                end

                16'h4001: begin //UART
                    ARADDR_P[63:32] = ARADDR;
                    ARVALID_P[1] = ARVALID;

                    ARREADY = ARREADY_P[1];
                    r_or_w[2:0] = 3'b101;

                    if(ARREADY_P[1]) nxt_state = RESP;
                    else nxt_state = current_state;
                end

                16'h4002: begin //TIMER
                    ARADDR_P[31:0] = ARADDR;
                    ARVALID_P[0] = ARVALID;
                    r_or_w[2:0] = 3'b110;

                    ARREADY = ARREADY_P[0];
                    if(ARREADY_P[0]) nxt_state = RESP;
                    else nxt_state = current_state;
                end

                default: begin // this condition happens when the core sends an unknown add
                    ARREADY = 1'b1;
                    nxt_state = RESP;
                    r_or_w[2:0] = 3'b111;
                end
                endcase
            end
        end

        RESP: begin
        if(R_OR_W[3]) begin 
        ///////// for write////////////////////////////////////
            if(R_OR_W[2]) begin //////// for CO_PRO
                BVALID = BVALID_P[2];
                BRESP = BRESP_P[5:4]; // core is not gonna use it bcoz it uses obi
                BREADY_P[2] = BREADY;

                if(BREADY) nxt_state = IDEL;
                else nxt_state = current_state;                 
            end
            else if(R_OR_W[1]) begin //////// for UART
                BVALID = BVALID_P[1];
                BRESP = BRESP_P[3:2]; // core is not gonna use it bcoz it uses obi
                BREADY_P[1] = BREADY;

                if(BREADY) nxt_state = IDEL;
                else nxt_state = current_state;                
            end
            else if(R_OR_W[0]) begin //////// for TIMER
                BVALID = BVALID_P[0];
                BRESP = BRESP_P[1:0]; // core is not gonna use it bcoz it uses obi
                BREADY_P[0] = BREADY;

                if(BREADY) nxt_state = IDEL;
                else nxt_state = current_state;
            end
            else begin // this condition happens when the core sends an unknown add
                BVALID = 1'b1;
                BRESP = 2'b00;     
                if(BREADY) nxt_state = IDEL;           
            end
        end

        if(!R_OR_W[3]) begin 
        ///////// for read///////////////////////////////////////////////
            if(!R_OR_W[2]) begin //////// for CO_PRO
                RDATA = RDATA_P[95:64];
                RRESP = RRESP_P[5:4];
                RVALID = RVALID_P[2];
                RREADY_P[2] = RREADY;

                if(RREADY) nxt_state = IDEL;
                else nxt_state = current_state;                  
            end
            else if(!R_OR_W[1]) begin //////// for UART
                RDATA = RDATA_P[63:32];
                RRESP = RRESP_P[3:2];
                RVALID = RVALID_P[1];
                RREADY_P[1] = RREADY;

                if(RREADY) nxt_state = IDEL;
                else nxt_state = current_state;                
            end
            else if(!R_OR_W[0]) begin //////// for TIMER
                RDATA = RDATA_P[31:0];
                RRESP = RRESP_P[1:0];
                RVALID = RVALID_P[0];
                RREADY_P[0] = RREADY;

                if(RREADY) nxt_state = IDEL;
                else nxt_state = current_state;
            end

            else begin // this condition happens when the core sends an unknown add
                RDATA = 32'b0;
                RRESP = 2'b00;
                RVALID = 1'b1;          
                if(RREADY) nxt_state = IDEL;      
            end
        end
        end

        default: nxt_state = IDEL;
    endcase
end

endmodule
