//`default_nettype none // to find undeclared wires

module top(
    input wire clk,
    input wire rst,

  // PULP clock enable (only used if COREV_CLUSTER = 1)
    input wire pulp_clock_en0,pulp_clock_en1,
  // Enable all clock gates for testing
    input wire scan_cg_en0,scan_cg_en1,

    // Core ID, Cluster ID, debug mode halt address and boot address are considered more or less static
    input wire [31:0] boot_addr0,boot_addr1,
    input wire [31:0] mtvec_addr0,mtvec_addr1,
    input wire [31:0] dm_halt_addr0,dm_halt_addr1,
    input wire [31:0] hart_id0,hart_id1,
    input wire [31:0] dm_exception_addr0,dm_exception_addr1,

    // Interrupt inputs
    input wire [31:0] irq0,irq1,
    output wire irq_ack0,irq_ack1,
    output wire [4:0] irq_id0,irq_id1,

    // Debug Interface
    input  wire debug_req0,debug_req1,
    output wire debug_havereset0,debug_havereset1,
    output wire debug_running0,debug_running1,
    output wire debug_halted0,debug_halted1,

    // CPU Control Signals
    input  wire fetch_enable0,fetch_enable1,
    output wire core_sleep0,core_sleep1    
);

///////////////////////////////// instruction side //////////////////////////////////////// 
 wire [1:0] req_ins;
 wire [1:0] gnt_ins;
 wire [1:0] rvalid_ins;
 wire [63:0] addr_ins;
 wire [63:0] rdata_ins;

/////////////////////////////////////// tcdm side //////////////////////////////////////////
 wire [3:0] req_mem;
 wire [3:0] gnt_mem;
 wire [3:0] rvalid_mem;
 wire [127:0] addr_mem;
 wire [127:0] rdata_mem;
 wire [3:0] we_mem;
 wire [15:0] be_mem;
 wire [127:0] wdata_mem;

////////////////////////////////////////// CORE0 //////////////////////////////////////////                               
// INSTR MEM 
wire req0_ins;
wire gnt0_ins;
wire [31:0] addr0_ins;
wire rvalid0_ins;
wire [31:0] rdata0_ins;

// TCDM 
wire req0_mem;
wire gnt0_mem;
wire [31:0] addr0_mem;
wire rvalid0_mem;
wire [31:0] rdata0_mem;
wire we0_mem;
wire [3:0] be0_mem;
wire [31:0] wdata0_mem;

//decoder
wire dmem_gnt0;
wire dmem_req0;
wire dmem_rvalid0;
wire [31:0] dmem_rdata0;

///////////////////////////////////////// CORE1 /////////////////////////////////////////                               
// INSTR MEM 
wire req1_ins;
wire gnt1_ins;
wire [31:0] addr1_ins;
wire rvalid1_ins;
wire [31:0] rdata1_ins;

// TCDM 
wire req1_mem;
wire gnt1_mem;
wire [31:0] addr1_mem;
wire rvalid1_mem;
wire [31:0] rdata1_mem;
wire we1_mem;
wire [3:0] be1_mem;
wire [31:0] wdata1_mem;

//decoder
wire dmem_gnt1;
wire dmem_req1;
wire dmem_rvalid1;
wire [31:0] dmem_rdata1;

///////////////////////////////// instruction side //////////////////////////////////////// 

instr_mem instrmem(.clk(clk),
                   .rst(rst),
                   
                   .req(req_ins),
                   .addr(addr_ins),
                   .gnt(gnt_ins),
                   .rvalid(rvalid_ins),
                   .rdata(rdata_ins));

instr_interconn instr_conn(.clk(clk),
                          .rst(rst),
// core0 connection                          
                          .req0(req0_ins),
                          .addr0(addr0_ins),
                          .gnt0(gnt0_ins),
                          .rvalid0(rvalid0_ins),
                          .rdata0(rdata0_ins),
// core1 conection          
                          .req1(req1_ins),
                          .addr1(addr1_ins),
                          .gnt1(gnt1_ins),
                          .rvalid1(rvalid1_ins),
                          .rdata1(rdata1_ins),
// I$ connection                          
                          .req(req_ins),
                          .addr(addr_ins),
                          .gnt(gnt_ins),
                          .rvalid(rvalid_ins),
                          .rdata(rdata_ins));

/////////////////////////////////////// tcdm side //////////////////////////////////////////

tcdm dmem(.clk(clk),
          .rst(rst),

          .req(req_mem),
          .addr(addr_mem),
          .we(we_mem),
          .be(be_mem),
          .wdata(wdata_mem),
          
          .gnt(gnt_mem),
          .rvalid(rvalid_mem),
          .rdata(rdata_mem));

log_interconnect log_interconn(.clk(clk),
                               .rst(rst),
/// CORE0                               
                               .req0(dmem_req0),
                               .addr0(addr0_mem),
                               .we0(we0_mem),
                               .be0(be0_mem),
                               .wdata0(wdata0_mem),
                               
                               .gnt0(dmem_gnt0),
                               .rvalid0(dmem_rvalid0),
                               .rdata0(dmem_rdata0),
/// CORE1
                               .req1(dmem_req1),
                               .addr1(addr1_mem),
                               .we1(we1_mem),
                               .be1(be1_mem),
                               .wdata1(wdata1_mem),
                               
                               .gnt1(dmem_gnt1),
                               .rvalid1(dmem_rvalid1),
                               .rdata1(dmem_rdata1),
/// TCDM conn                               
                               .req(req_mem),
                               .addr(addr_mem),
                               .we(we_mem),
                               .be(be_mem),
                               .wdata(wdata_mem),
                               
                               .gnt(gnt_mem),
                               .rvalid(rvalid_mem),
                               .rdata(rdata_mem));

////////////////////////////////////////// CORE0 //////////////////////////////////////////                               

cv32e40p_top #(.COREV_PULP(1)) core0(.clk_i(clk),
                   .rst_ni(rst),
                   
                   .pulp_clock_en_i(pulp_clock_en0),
                   .scan_cg_en_i(scan_cg_en0),
                   
                   .boot_addr_i(boot_addr0),
                   .mtvec_addr_i(mtvec_addr0),
                   .dm_halt_addr_i(dm_halt_addr0),
                   .hart_id_i(hart_id0),
                   .dm_exception_addr_i(dm_exception_addr0),
                   
// INSTRUCTION MEM
                   .instr_req_o(req0_ins),
                   .instr_gnt_i(gnt0_ins),
                   .instr_rvalid_i(rvalid0_ins),
                   .instr_addr_o(addr0_ins),
                   .instr_rdata_i(rdata0_ins),
                   
// DATA MEM
                   .data_req_o(req0_mem),
                   .data_gnt_i(gnt0_mem),
                   .data_rvalid_i(rvalid0_mem),
                   .data_we_o(we0_mem),
                   .data_be_o(be0_mem),
                   .data_addr_o(addr0_mem),
                   .data_wdata_o(wdata0_mem),
                   .data_rdata_i(rdata0_mem),
                   
// IRQ Service
                   .irq_i(irq0),
                   .irq_ack_o(irq_ack0),
                   .irq_id_o(irq_id0),

// DEBUG INTERFACE 
                   .debug_req_i(debug_req0),
                   .debug_havereset_o(debug_havereset0),
                   .debug_running_o(debug_running0),
                   .debug_halted_o(debug_halted0),
                   
// CPU ctrl signal
                    .fetch_enable_i(fetch_enable0),
                    .core_sleep_o(core_sleep0));

///////////////////////////// decoder core0//////////////////////////////
decoder decoder_core0(
                 .clk(clk),
                 .rst(rst),
// core conn  
                 .req(req0_mem),
                 .gnt(gnt0_mem),
                 .addr(addr0_mem),
                 .rdata(rdata0_mem),
                 .rvalid(rvalid0_mem),
//log_inncon conn
                 .dmem_gnt(dmem_gnt0),
                 .dmem_req(dmem_req0),
                 .dmem_rvalid(dmem_rvalid0),
                 .dmem_rdata(dmem_rdata0),
// bridge conn
                 .bridge_gnt(),
                 .bridge_req(),
                 .bridge_rvalid(),
                 .bridge_rdata());

///////////////////////////////////////// CORE1 /////////////////////////////////////////                               

cv32e40p_top #(.COREV_PULP(1)) core1(.clk_i(clk),
                   .rst_ni(rst),
                   
                   .pulp_clock_en_i(pulp_clock_en1),
                   .scan_cg_en_i(scan_cg_en1),
                   
                   .boot_addr_i(boot_addr1),
                   .mtvec_addr_i(mtvec_addr1),
                   .dm_halt_addr_i(dm_halt_addr1),
                   .hart_id_i(hart_id1),
                   .dm_exception_addr_i(dm_exception_addr1),
                   
// INSTRUCTION MEM
                   .instr_req_o(req1_ins),
                   .instr_gnt_i(gnt1_ins),
                   .instr_rvalid_i(rvalid1_ins),
                   .instr_addr_o(addr1_ins),
                   .instr_rdata_i(rdata1_ins),
                   
// DATA MEM
                   .data_req_o(req1_mem),
                   .data_gnt_i(gnt1_mem),
                   .data_rvalid_i(rvalid1_mem),
                   .data_we_o(we1_mem),
                   .data_be_o(be1_mem),
                   .data_addr_o(addr1_mem),
                   .data_wdata_o(wdata1_mem),
                   .data_rdata_i(rdata1_mem),
                   
// IRQ Service
                   .irq_i(irq1),
                   .irq_ack_o(irq_ack1),
                   .irq_id_o(irq_id1),

// DEBUG INTERFACE 
                   .debug_req_i(debug_req1),
                   .debug_havereset_o(debug_havereset1),
                   .debug_running_o(debug_running1),
                   .debug_halted_o(debug_halted1),
                   
// CPU ctrl signal
                    .fetch_enable_i(fetch_enable1),
                    .core_sleep_o(core_sleep1));

///////////////////////////// decoder core0//////////////////////////////
decoder decoder_core1(
                 .clk(clk),
                 .rst(rst),
// core conn  
                 .req(req1_mem),
                 .gnt(gnt1_mem),
                 .addr(addr1_mem),
                 .rdata(rdata1_mem),
                 .rvalid(rvalid1_mem),
//log_inncon conn
                 .dmem_gnt(dmem_gnt1),
                 .dmem_req(dmem_req1),
                 .dmem_rvalid(dmem_rvalid1),
                 .dmem_rdata(dmem_rdata1),
// bridge conn
                 .bridge_gnt(),
                 .bridge_req(),
                 .bridge_rvalid(),
                 .bridge_rdata());

endmodule