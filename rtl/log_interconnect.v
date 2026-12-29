module log_interconnect(
    input wire clk,
    input wire rst,
// from the cores 
    input  wire        req0,req1,
    input  wire [31:0] addr0,addr1,
    input  wire        we0,we1,
    input  wire [3:0]  be0,be1,
    input  wire [31:0] wdata0,wdata1,

    output reg         gnt0,gnt1,
    output reg         rvalid0,rvalid1,
    output reg  [31:0] rdata0,rdata1, 

// from the tcdm
    output reg [3:0] req,
    output reg [127:0] addr,
    output reg [3:0] we,
    output reg [15:0] be,
    output reg [127:0] wdata,

    input wire [3:0] gnt,
    input wire [3:0] rvalid,
    input wire [127:0] rdata
);

reg [1:0] bank_sel0;
reg [1:0] bank_sel1;
reg prio;

wire conflict = req0 && req1 && (addr0[3:2] == addr1[3:2]) ;

always @(posedge clk or negedge rst) begin  // rvalid and rdata happens one cycle later so we need a small mem element 
    if(!rst) begin
            bank_sel0 <= 2'b00;
            bank_sel1 <= 2'b00;
            rvalid0 <= 1'b0;
            rvalid1 <= 1'b0;
            prio <= 1'b0;
    end

    else begin
            bank_sel0 <= addr0[3:2];
            bank_sel1 <= addr1[3:2]; 
            rvalid0 <= req0 && gnt0; //rvalid[banl_sel0]; using like this bcoz when both core asks same bank at same time 
            rvalid1 <= req1 && gnt1;// rvalid[banl_sel1];

            if(conflict) prio <= ~prio;
    end
end

always @(*) begin

    addr = 128'b0;
    we = 4'b0;
    be = 16'b0;
    wdata = 128'b0;

    req = 4'b0;
    gnt0 = 1'b0;
    gnt1 = 1'b0;

    rdata0 = rdata[bank_sel0*32+:32];
    rdata1 = rdata[bank_sel1*32+:32];

    if(req0 && req1 && (addr0[3:2] == addr1[3:2])) begin
        if(prio) begin
            case(addr1[3:2])

            2'b00: begin
                req[0] = req1;
                addr[0*32+:32] = addr1;
                we[0] = we1;
                be[0*4+:4] = be1;
                wdata[0*32+:32] = wdata1; 

                gnt1 = gnt[0];
            end 
            2'b01: begin 
                    req[1] = req1;
                    addr[1*32+:32] = addr1;
                    we[1] = we1;
                    be[1*4+:4] = be1;
                    wdata[1*32+:32] = wdata1; 

                    gnt1 = gnt[1];  
            end                     
            2'b10: begin
                    req[2] = req1;
                    addr[2*32+:32] = addr1;
                    we[2] = we1;
                    be[2*4+:4] = be1;
                    wdata[2*32+:32] = wdata1; 

                    gnt1 = gnt[2];
            end 
            2'b11: begin 
                    req[3] = req1;
                    addr[3*32+:32] = addr1;
                    we[3] = we1;
                    be[3*4+:4] = be1;
                    wdata[3*32+:32] = wdata1; 

                    gnt1 = gnt[3];
            end
            endcase            
        end

        else begin

            case(addr0[3:2])

            2'b00: begin
                req[0] = req0;
                addr[0*32+:32] = addr0;
                we[0] = we0;
                be[0*4+:4] = be0;
                wdata[0*32+:32] = wdata0; 

                gnt0 = gnt[0];
            end 
            2'b01: begin 
                    req[1] = req0;
                    addr[1*32+:32] = addr0;
                    we[1] = we0;
                    be[1*4+:4] = be0;
                    wdata[1*32+:32] = wdata0; 

                    gnt0 = gnt[1];
            end                     
            2'b10: begin
                    req[2] = req0;
                    addr[2*32+:32] = addr0;
                    we[2] = we0;
                    be[2*4+:4] = be0;
                    wdata[2*32+:32] = wdata0; 

                    gnt0 = gnt[2];
            end 
            2'b11: begin 
                    req[3] = req0;
                    addr[3*32+:32] = addr0;
                    we[3] = we0;
                    be[3*4+:4] = be0;
                    wdata[3*32+:32] = wdata0; 

                    gnt0 = gnt[3];
            end
            endcase

        end
    end

    else begin

    if(req0) begin

            case(addr0[3:2])

            2'b00: begin
                req[0] = req0;
                addr[0*32+:32] = addr0;
                we[0] = we0;
                be[0*4+:4] = be0;
                wdata[0*32+:32] = wdata0; 

                gnt0 = gnt[0];
            end 
            2'b01: begin 
                    req[1] = req0;
                    addr[1*32+:32] = addr0;
                    we[1] = we0;
                    be[1*4+:4] = be0;
                    wdata[1*32+:32] = wdata0; 

                    gnt0 = gnt[1];
            end                     
            2'b10: begin
                    req[2] = req0;
                    addr[2*32+:32] = addr0;
                    we[2] = we0;
                    be[2*4+:4] = be0;
                    wdata[2*32+:32] = wdata0; 

                    gnt0 = gnt[2];
            end 
            2'b11: begin 
                    req[3] = req0;
                    addr[3*32+:32] = addr0;
                    we[3] = we0;
                    be[3*4+:4] = be0;
                    wdata[3*32+:32] = wdata0; 

                    gnt0 = gnt[3];
            end
            endcase
    end

    if(req1) begin

            case(addr1[3:2])

            2'b00: begin
                req[0] = req1;
                addr[0*32+:32] = addr1;
                we[0] = we1;
                be[0*4+:4] = be1;
                wdata[0*32+:32] = wdata1; 

                gnt1 = gnt[0];
            end 
            2'b01: begin 
                    req[1] = req1;
                    addr[1*32+:32] = addr1;
                    we[1] = we1;
                    be[1*4+:4] = be1;
                    wdata[1*32+:32] = wdata1; 

                    gnt1 = gnt[1];  
            end                     
            2'b10: begin
                    req[2] = req1;
                    addr[2*32+:32] = addr1;
                    we[2] = we1;
                    be[2*4+:4] = be1;
                    wdata[2*32+:32] = wdata1; 

                    gnt1 = gnt[2];
            end 
            2'b11: begin 
                    req[3] = req1;
                    addr[3*32+:32] = addr1;
                    we[3] = we1;
                    be[3*4+:4] = be1;
                    wdata[3*32+:32] = wdata1; 

                    gnt1 = gnt[3];
            end
            endcase
    end        
end
end

endmodule