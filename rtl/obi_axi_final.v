module master_slave(
    input wire clk,
    input wire rst,

    //masster side
    input wire req,
    input wire [31:0] addr,
    input wire we,
    input wire [3:0] be,
    input wire [31:0] w_data,

    output reg r_valid,
    output reg[31:0] r_data,
    output reg gnt,

    //slave side
    output reg [31:0] AW_ADDR,
    output reg AW_VALID,
    input wire  AW_READY,

    output reg [31:0] W_DATA,
    output reg [3:0] W_STRB,
    output reg  W_VALID,
    input wire W_READY,

    output reg B_READY,
    input wire B_VALID,
    input wire [1:0] B_RESP,

    output reg [31:0] AR_ADDR,
    output reg AR_VALID,
    input wire AR_READY,

    input wire [31:0] R_DATA,
    input wire [1:0] R_RESP,
    input wire R_VALID,
    output reg R_READY

);

localparam MASTER_IDEL = 1'b1,
           MASTER_REQ  = 1'b0;

localparam [1:0] SLAVE_IDEL = 2'b01,
                 SLAVE_BUSY = 2'b10,
                 SLAVE_RESP = 2'b11;

reg m_current,m_nxt;
reg [1:0] s_current,s_nxt;

reg outstanding;

reg [31:0] addr_q , w_data_q;
reg we_q;
reg [3:0] be_q;

reg AW_C , W_C;

/*initial begin
    m_current = MASTER_IDEL;
    s_current = SLAVE_IDEL;
end*/

always@(posedge clk or negedge rst) begin
    if(!rst) begin
        m_current <= MASTER_IDEL;
        s_current <= SLAVE_IDEL;  
        outstanding <= 1'b0;
    end
    else begin
        m_current <= m_nxt;
        s_current <= s_nxt;
        if(req & gnt) outstanding <= 1'b1;
        else if(r_valid) outstanding <= 1'b0;
    end
end

// MASTER FSM 
always@(*) begin
    m_nxt = m_current;

    case(m_current)

    MASTER_IDEL: if(req && !outstanding) m_nxt = MASTER_REQ;

    MASTER_REQ: if(req && gnt) m_nxt = MASTER_IDEL; 
    
    endcase
end 

always@(posedge clk)begin
    if(req && gnt) begin
        addr_q <= addr;
        we_q <= we;
        be_q <= be;
        w_data_q <= w_data;
    end    

    if(s_current == SLAVE_BUSY && we_q) begin
        if(AW_READY) AW_C <= 1'b1;
        if(W_READY) W_C <= 1'b1;
    end 
        else begin
            AW_C <= 0;
            W_C <= 0;
        end
end

//SLAVE FSM
always@(*) begin
    s_nxt = s_current;

    AW_ADDR = addr_q;
    AW_VALID = 1'b0;
    W_DATA = w_data_q;
    W_STRB = be_q;
    W_VALID = 1'b0;
    B_READY = 1'b0;
    AR_ADDR = addr_q;
    AR_VALID = 1'b0;
    R_READY = 1'b0;

    r_data = R_DATA;
    r_valid =1'b0;
    gnt = 1'b0;


    case(s_current)

    SLAVE_IDEL: begin
        gnt = 1;
        if(req) s_nxt = SLAVE_BUSY;
    end

    SLAVE_BUSY: begin
        if(we_q) begin // write
            if(AW_C) AW_VALID = 1'b0;
            else AW_VALID = 1'b1;
            if(W_C) W_VALID = 1'b0;
            else W_VALID = 1'b1;
            if(AW_C && W_C) s_nxt = SLAVE_RESP;
        end
        else if(!we_q) begin //read
            AR_VALID = 1'b1;
            if(AR_READY) s_nxt = SLAVE_RESP;
        end
    end

    SLAVE_RESP: begin
        if(we_q) begin
            if(B_VALID) begin
                B_READY = 1'b1;
                r_valid = 1'b1;
                s_nxt = SLAVE_IDEL;
            end
        end

        else if(!we_q) begin
            if(R_VALID) begin
                r_valid = 1'b1;
                R_READY = 1'b1;
                s_nxt =SLAVE_IDEL;
            end
        end
    end
    endcase
end

endmodule 