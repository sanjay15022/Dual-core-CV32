module instr_interconn(
    input wire clk,
    input wire rst,

// from the cores 
    input wire req0,req1,
    input wire [31:0] addr0,addr1,

    output reg gnt0,gnt1,
    output reg rvalid0,rvalid1,
    output reg [31:0] rdata0,rdata1,

// from the instr mem

    output reg [1:0] req,
    output reg [63:0] addr,

   input wire [1:0] gnt,
   input wire [1:0] rvalid,
   input wire [63:0] rdata    
);

reg  bank_sel0;
reg bank_sel1;
reg prio;

wire conflict = req0 && req1 && (addr0[2] == addr1[2]) ;

always @(posedge clk or negedge rst) begin
    if(!rst) begin
            bank_sel0 <= 1'b0;
            bank_sel1 <= 1'b0;
            rvalid0 <= 1'b0;
            rvalid1 <= 1'b0;
            prio <= 1'b0;
    end

    else begin

            bank_sel0 <= addr0[2];
            bank_sel1 <= addr1[2]; 
            rvalid0 <= req0 && gnt0; //rvalid[banl_sel0]; using like this bcoz when both core asks same bank at same time 
            rvalid1 <= req1 && gnt1;// rvalid[banl_sel1];

            if(conflict) prio <= ~prio;       
    end
end

always @(*) begin

    addr = 64'b0;
    req = 2'b0;
    gnt0 = 1'b0;
    gnt1 = 1'b0;

    rdata0 = rdata[bank_sel0*32+:32];
    rdata1 = rdata[bank_sel1*32+:32];

    if(req0 && req1 && (addr0[2] == addr1[2])) begin
        if(prio) begin
            case(addr1[2])
            
                1'b0: begin    
                    req[0] = req1;
                    gnt1 = gnt[0];
                    addr[0*32+:32] = addr1;
                end

                1'b1: begin
                    req[1] = req1;
                    gnt1 = gnt[1];
                    addr[1*32+:32] = addr1;

                end
            endcase            
        end

        if(!prio) begin

            case(addr0[2])
            
                1'b0: begin    
                    req[0] = req0;
                    gnt0 = gnt[0];
                    addr[0*32+:32] = addr0;

                end

                1'b1: begin
                    req[1] = req0;
                    gnt0 = gnt[1];
                    addr[1*32+:32] = addr0;

                end
            endcase            
        end
    end


    else begin
        
        if(req0) begin

            case(addr0[2])
            
                1'b0: begin    
                    req[0] = req0;
                    gnt0 = gnt[0];
                    addr[0*32+:32] = addr0;

                end

                1'b1: begin
                    req[1] = req0;
                    gnt0 = gnt[1];
                    addr[1*32+:32] = addr0;

                end
            endcase

        end

        if(req1) begin

            case(addr1[2])
            
                1'b0: begin    
                    req[0] = req1;
                    gnt1 = gnt[0];
                    addr[0*32+:32] = addr1;

                end

                1'b1: begin
                    req[1] = req1;
                    gnt1 = gnt[1];
                    addr[1*32+:32] = addr1;

                end
            endcase
        end
    end
end

endmodule 