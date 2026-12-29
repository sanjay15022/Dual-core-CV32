`timescale 1ns/1ps
// =====================================================================================
//  tb_hard : hard test for the two-core Harvard SoC, with automatic diagnosis
//
//  PART A  decoder + OBI-to-AXI bridge, 3000 random accesses, slow/random AXI slave
//  PART B  full top.v, both CV32E40P cores run program.hex (13 tests)
//
//  Files it needs in the run folder : program.hex   (program.hex is not used)
//  Files it writes                  : trace.txt      (every DMEM access, for debugging)
//  Optional                         : -testplusarg vcd   writes tb_hard.vcd
//
//  HOW TO READ A FAILURE: fix the FIRST error printed. Each error says what was
//  expected, what came, and "LOOK AT" = the file that most likely has the bug.
// =====================================================================================
module tb_hard;

localparam NTEST     = 13;
localparam MAXPRINT  = 5;          // printed errors per error type
localparam HANG_LIM  = 1500;       // cycles without a DMEM grant or test progress = hang
localparam NCODE     = 24;

reg clk = 0, rst = 0, fetch_en = 0;
always #5 clk = ~clk;

// ------------------------------------------------------------------ design under test
top dut(
    .clk(clk), .rst(rst),
    .pulp_clock_en0(1'b0), .pulp_clock_en1(1'b0),
    .scan_cg_en0(1'b0), .scan_cg_en1(1'b0),
    .boot_addr0(32'h80), .boot_addr1(32'h80),
    .mtvec_addr0(32'h0), .mtvec_addr1(32'h0),
    .dm_halt_addr0(32'h0), .dm_halt_addr1(32'h0),
    .hart_id0(32'd0), .hart_id1(32'd1),
    .dm_exception_addr0(32'h0), .dm_exception_addr1(32'h0),
    .irq0(32'h0), .irq1(32'h0),
    .irq_ack0(), .irq_ack1(), .irq_id0(), .irq_id1(),
    .debug_req0(1'b0), .debug_req1(1'b0),
    .debug_havereset0(), .debug_havereset1(),
    .debug_running0(), .debug_running1(),
    .debug_halted0(), .debug_halted1(),
    .fetch_enable0(fetch_en), .fetch_enable1(fetch_en),
    .core_sleep0(), .core_sleep1());

tb_bridge_unit u_bridge();         // PART A

// ------------------------------------------------------------------ put both cores in arrays
wire        d_req [0:1], d_gnt [0:1], d_we [0:1], d_rv [0:1];   // core <-> decoder
wire [31:0] d_addr[0:1], d_wd [0:1], d_rd [0:1];
wire [3:0]  d_be  [0:1];
wire        m_req [0:1], m_gnt [0:1], m_rv [0:1];               // decoder <-> log_interconnect
wire [31:0] m_rd  [0:1];
wire        i_req [0:1], i_gnt [0:1], i_rv [0:1];               // instruction side
wire [31:0] i_addr[0:1], i_rd [0:1];
wire [1:0]  dec_st[0:1];

assign d_req[0]=dut.req0_mem;    assign d_req[1]=dut.req1_mem;
assign d_gnt[0]=dut.gnt0_mem;    assign d_gnt[1]=dut.gnt1_mem;
assign d_we[0]=dut.we0_mem;      assign d_we[1]=dut.we1_mem;
assign d_be[0]=dut.be0_mem;      assign d_be[1]=dut.be1_mem;
assign d_addr[0]=dut.addr0_mem;  assign d_addr[1]=dut.addr1_mem;
assign d_wd[0]=dut.wdata0_mem;   assign d_wd[1]=dut.wdata1_mem;
assign d_rv[0]=dut.rvalid0_mem;  assign d_rv[1]=dut.rvalid1_mem;
assign d_rd[0]=dut.rdata0_mem;   assign d_rd[1]=dut.rdata1_mem;
assign m_req[0]=dut.dmem_req0;   assign m_req[1]=dut.dmem_req1;
assign m_gnt[0]=dut.dmem_gnt0;   assign m_gnt[1]=dut.dmem_gnt1;
assign m_rv[0]=dut.dmem_rvalid0; assign m_rv[1]=dut.dmem_rvalid1;
assign m_rd[0]=dut.dmem_rdata0;  assign m_rd[1]=dut.dmem_rdata1;
assign i_req[0]=dut.req0_ins;    assign i_req[1]=dut.req1_ins;
assign i_gnt[0]=dut.gnt0_ins;    assign i_gnt[1]=dut.gnt1_ins;
assign i_rv[0]=dut.rvalid0_ins;  assign i_rv[1]=dut.rvalid1_ins;
assign i_addr[0]=dut.addr0_ins;  assign i_addr[1]=dut.addr1_ins;
assign i_rd[0]=dut.rdata0_ins;   assign i_rd[1]=dut.rdata1_ins;
assign dec_st[0]=dut.decoder_core0.current_state;
assign dec_st[1]=dut.decoder_core1.current_state;

// ------------------------------------------------------------------ helper functions
function string test_name(input integer n);
    case(n)
        0:  test_name = "boot";
        1:  test_name = "word walk over all banks";
        2:  test_name = "back-to-back burst";
        3:  test_name = "both cores on the same bank";
        4:  test_name = "byte load/store";
        5:  test_name = "half-word load/store";
        6:  test_name = "same word, different bytes";
        7:  test_name = "misaligned access";
        8:  test_name = "load-use chain";
        9:  test_name = "ping-pong between cores";
        10: test_name = "read the other core's data";
        11: test_name = "address bits / row aliasing";
        12: test_name = "jump-heavy code fetch";
        13: test_name = "random mix";
        default: test_name = "finished";
    endcase
endfunction

function string code_name(input integer c);
    case(c)
        1:  code_name = "E01 X or Z on a control signal";
        2:  code_name = "E02 request changed before it was granted";
        3:  code_name = "E03 reply without a pending request";
        4:  code_name = "E04 reply missing 1 cycle after the grant";
        5:  code_name = "E05 decoder granted while a reply is still pending";
        6:  code_name = "E06 decoder routed a request to the wrong side";
        7:  code_name = "E07 load data wrong, but the bank holds the right data";
        8:  code_name = "E08 load data wrong, and the bank is wrong too";
        9:  code_name = "E09 store wrote the wrong data into the bank";
        10: code_name = "E10 both cores granted on the same bank";
        11: code_name = "E11 one core lost two conflicts in a row (unfair)";
        12: code_name = "E12 wrong instruction word fetched";
        13: code_name = "E13 fetch reply missing 1 cycle after the grant";
        14: code_name = "E14 both cores granted on the same IMEM bank";
        15: code_name = "E15 program self-check failed";
        16: code_name = "E16 core took an exception";
        17: code_name = "E17 HANG";
        18: code_name = "E18 program.hex not loaded";
        default: code_name = "unknown";
    endcase
endfunction

function string look_at(input integer c);
    case(c)
        1:  look_at = "top.v wiring (floating or misspelled wire) of the port named above";
        2:  look_at = "the CORE side: gnt or rvalid glitch in decoder_final_final.v";
        3:  look_at = "decoder_final_final.v: rvalid default / reply part of the always block";
        4:  look_at = "log_interconnect.v rvalid0/rvalid1, then decoder WAIT_DMEM state";
        5:  look_at = "decoder_final_final.v: condition (current_state == IDEL || rvalid)";
        6:  look_at = "decoder_final_final.v: addr[31:16] comparison and req defaults";
        7:  look_at = "log_interconnect.v: bank_sel0/bank_sel1 and rdata mux, or decoder rdata";
        8:  look_at = "an earlier store: see E09, or row/addr bits in bank_bram.v";
        9:  look_at = "log_interconnect.v addr/we/be/wdata mux, tsdm_crct.v slices, bank_bram.v be and row";
        10: look_at = "log_interconnect.v: conflict branch";
        11: look_at = "log_interconnect.v: prio register";
        12: look_at = "instr_interconnect.v bank_sel/rdata mux, or bank_instr_mem.v row and hex split";
        13: look_at = "instr_interconnect.v rvalid0/rvalid1";
        14: look_at = "instr_interconnect.v: conflict branch";
        15: look_at = "the first E01..E14 error above; if there is none, the core got correct data";
        16: look_at = "E12 above (bad instruction), or the program address in mepc";
        17: look_at = "the state dump printed with this error";
        18: look_at = "the folder you run xsim from: program.hex must be there";
        default: look_at = "-";
    endcase
endfunction

// ------------------------------------------------------------------ bookkeeping
reg  [31:0] hexmem [0:1023];
reg  [31:0] gold   [0:16383];      // correct copy of the 64 KB DMEM
integer err_cnt [0:NCODE-1];
integer total_err = 0;
integer cyc = 0, last_progress = 0;
integer cur_test [0:1];
integer fails [0:31];              // fails[core*16 + test]
integer t_start [0:31], t_cycles [0:31], t_conf [0:31];
reg     reached [0:31];
reg     finished [0:1];
integer trace, first_err_cyc = -1;

// last 12 accesses of each core
reg [31:0] h_addr [0:31], h_data [0:31];
reg [3:0]  h_be   [0:31];
reg        h_we   [0:31];
integer    h_cyc  [0:31], h_n [0:1];

// statistics
integer s_ld=0, s_st=0, s_byte=0, s_half=0, s_word=0, s_partial=0;
integer s_dconf=0, s_iconf=0, s_overlap=0, s_wait=0, s_ifetch=0;
integer s_bankst [0:3], s_bankld [0:3];
integer s_samew = 0;

// state of the checks (d_ = data port, i_ = fetch port, st_ = last store, mb_ = mailbox)
reg        d_pend [0:1], d_pwe [0:1];  reg [31:0] d_paddr[0:1], d_pexp[0:1]; reg [3:0] d_pbe[0:1];
integer    d_pcyc [0:1];
reg        d_held [0:1], h_pwe[0:1];   reg [31:0] h_paddr[0:1], h_pwd[0:1];  reg [3:0] h_pbe[0:1];
reg        i_pend [0:1];               reg [31:0] i_paddr[0:1];
reg        st_chk [0:1];               reg [31:0] st_addr[0:1];              reg [3:0] st_be[0:1];
reg [31:0] last_fetch[0:1], mb_got[0:1], mb_exp[0:1], mb_adr[0:1], mb_pc[0:1], mb_cause[0:1], mb_epc[0:1];
integer    lost [0:1];
integer    c, nb, idx, t;
reg [31:0] w, m, bw;
reg        dconf, iconf;

initial for(int k = 0; k < 2; k = k + 1) begin
    d_pend[k]=0; d_pwe[k]=0; d_paddr[k]=0; d_pexp[k]=0; d_pbe[k]=0; d_pcyc[k]=0; d_held[k]=0; i_pend[k]=0; i_paddr[k]=0;
    st_chk[k]=0; st_addr[k]=0; st_be[k]=0; last_fetch[k]=0; lost[k]=0;
    h_pwe[k]=0; h_paddr[k]=0; h_pwd[k]=0; h_pbe[k]=0;
    mb_got[k]=0; mb_exp[k]=0; mb_adr[k]=0; mb_pc[k]=0; mb_cause[k]=0; mb_epc[k]=0;
end

task note_error(input integer code, input integer core);
    begin
        err_cnt[code] = err_cnt[code] + 1;
        total_err     = total_err + 1;
        fails[core*16 + cur_test[core]] = fails[core*16 + cur_test[core]] + 1;
        if(first_err_cyc < 0) first_err_cyc = cyc;
    end
endtask

task head(input integer code, input integer core);
    $display("\n[ERROR] %0s", code_name(code));
    $display("   when    : cycle %0d (%0t), core%0d, test %0d (%0s)",
             cyc, $time, core, cur_test[core], test_name(cur_test[core]));
endtask

task tail(input integer code);
    begin
        $display("   LOOK AT : %0s", look_at(code));
        if(err_cnt[code] == MAXPRINT) $display("   (more errors of this type are counted but not printed)");
    end
endtask

function bit show(input integer code); show = (err_cnt[code] <= MAXPRINT); endfunction

task history(input integer core);
    integer k, n, j;
    begin
        n = (h_n[core] < 12) ? h_n[core] : 12;
        $display("   last %0d DMEM accesses of core%0d (oldest first):", n, core);
        for(k = n; k > 0; k = k - 1) begin
            j = core*16 + ((h_n[core] - k) % 16);
            if(h_we[j]) $display("      cycle %0d  STORE [%h] bank %0d row %0d  be=%b  data=%h", h_cyc[j],
                                 h_addr[j], h_addr[j][3:2], h_addr[j][15:4], h_be[j], h_data[j]);
            else        $display("      cycle %0d  LOAD  [%h] bank %0d row %0d  be=%b", h_cyc[j],
                                 h_addr[j], h_addr[j][3:2], h_addr[j][15:4], h_be[j]);
        end
    end
endtask

function [31:0] bank_word(input [31:0] a);
    case(a[3:2])
        2'd0: bank_word = dut.dmem.bank0.bank[a[15:4]];
        2'd1: bank_word = dut.dmem.bank1.bank[a[15:4]];
        2'd2: bank_word = dut.dmem.bank2.bank[a[15:4]];
        2'd3: bank_word = dut.dmem.bank3.bank[a[15:4]];
    endcase
endfunction

function [31:0] mask(input [3:0] be);
    mask = {{8{be[3]}},{8{be[2]}},{8{be[1]}},{8{be[0]}}};
endfunction

function string st_name(input [1:0] s);
    case(s) 2'd0: st_name="IDEL"; 2'd1: st_name="WAIT_DMEM"; 2'd2: st_name="WAIT_BRIDGE"; default: st_name="?"; endcase
endfunction

// which address really holds this value? helps to see a wrong bank or row
task where_is(input [31:0] v);
    integer k, hits;
    begin
        hits = 0;
        for(k = 0; k < 16384 && hits < 3; k = k + 1)
            if(gold[k] === v) begin
                $display("   hint    : the value %h belongs to address %h (bank %0d, row %0d)", v, k*4, k[1:0], k/4);
                hits = hits + 1;
            end
        if(hits == 0 && v[31:16] == 16'hBAD0)
            $display("   hint    : %h is the never-written pattern of address %h", v, {16'h0, v[13:0], 2'b00});
    end
endtask

task dump_state;
    integer c;
    begin
        $display("   ---- state dump ----");
        for(c = 0; c < 2; c = c + 1) begin
            $display("   core%0d: test %0d (%0s), last fetch address %h", c, cur_test[c], test_name(cur_test[c]), last_fetch[c]);
            $display("      core -> decoder : req=%b gnt=%b we=%b addr=%h rvalid=%b", d_req[c], d_gnt[c], d_we[c], d_addr[c], d_rv[c]);
            $display("      decoder         : state=%0s", st_name(dec_st[c]));
            $display("      decoder -> dmem : req=%b gnt=%b rvalid=%b", m_req[c], m_gnt[c], m_rv[c]);
            $display("      fetch           : req=%b gnt=%b addr=%h rvalid=%b", i_req[c], i_gnt[c], i_addr[c], i_rv[c]);
            if(dec_st[c] == 2'd1 && !m_rv[c]) $display("      => decoder waits for a DMEM reply that does not come");
            if(d_req[c] === 1'b1 && d_gnt[c] !== 1'b1) $display("      => core%0d asks for DMEM but gets no grant", c);
            if(d_pend[c]) $display("      => core%0d is waiting for the reply of address %h", c, d_paddr[c]);
            if(i_req[c] === 1'b1 && i_gnt[c] !== 1'b1) $display("      => core%0d cannot fetch instructions", c);
            history(c);
        end
        $display("   log_interconnect : prio=%b conflict=%b", dut.log_interconn.prio, dut.log_interconn.conflict);
    end
endtask

// ------------------------------------------------------------------ start
integer i;
initial begin
    for(i = 0; i < NCODE; i = i + 1) err_cnt[i] = 0;
    for(i = 0; i < 32; i = i + 1) begin
        fails[i] = 0; reached[i] = 0; t_start[i] = 0; t_cycles[i] = 0; t_conf[i] = 0;
        h_addr[i] = 0; h_data[i] = 0; h_be[i] = 0; h_we[i] = 0; h_cyc[i] = 0;
    end
    for(i = 0; i < 4; i = i + 1) begin s_bankst[i] = 0; s_bankld[i] = 0; end
    for(i = 0; i < 2; i = i + 1) begin cur_test[i] = 0; finished[i] = 0; h_n[i] = 0; reached[i*16] = 1; end
    trace = $fopen("trace.txt", "w");
    $fdisplay(trace, "cycle core test  op    address   bank row  be    data");
`ifndef NO_VCD
    if($test$plusargs("vcd")) begin $dumpfile("tb_hard.vcd"); $dumpvars(0, tb_hard); end
`endif
    for(i = 0; i < 1024; i = i + 1) hexmem[i] = 32'hx;
    $readmemh("program.hex", hexmem);
    #1;                                         // after the memories' own initial blocks
    for(i = 0; i < 512; i = i + 1) begin
        dut.instrmem.bank0.bank[i] = hexmem[2*i];
        dut.instrmem.bank1.bank[i] = hexmem[2*i+1];
    end
    // every DMEM word gets its own pattern, so a wrong bank or row is visible at once
    for(i = 0; i < 16384; i = i + 1) gold[i] = 32'hBAD00000 | i;
    gold[16'hE000 >> 2] = 0;                    // barrier flags start at 0
    gold[16'hE004 >> 2] = 0;
    for(i = 0; i < 4096; i = i + 1) begin
        dut.dmem.bank0.bank[i] = gold[4*i];
        dut.dmem.bank1.bank[i] = gold[4*i+1];
        dut.dmem.bank2.bank[i] = gold[4*i+2];
        dut.dmem.bank3.bank[i] = gold[4*i+3];
    end
    if((^hexmem[32]) === 1'bx || hexmem[32] == 0) begin
        err_cnt[18] = 1; total_err = 1;
        $display("\n[ERROR] %0s\n   LOOK AT : %0s", code_name(18), look_at(18));
        $finish;
    end
    wait(u_bridge.done);
    $display("\n==================== PART B : full SoC, both cores ====================");
    repeat(4) @(negedge clk);
    rst = 1;
    repeat(2) @(negedge clk);
    fetch_en = 1;
end

// ------------------------------------------------------------------ all checks, once per cycle
always @(negedge clk) if(rst) begin
    cyc = cyc + 1;

    // ---- 1. did the stores of the last cycle reach the right bank with the right bytes?
    for(c = 0; c < 2; c = c + 1) if(st_chk[c]) begin
        st_chk[c] = 0;
        bw = bank_word(st_addr[c]);
        if(bw !== gold[st_addr[c][15:2]]) begin
            note_error(9, c);
            if(show(9)) begin
                head(9, c);
                $display("   store   : address %h (bank %0d, row %0d) be=%b", st_addr[c], st_addr[c][3:2], st_addr[c][15:4], st_be[c]);
                $display("   expected: %h   bank has: %h   wrong bits: %h", gold[st_addr[c][15:2]], bw, gold[st_addr[c][15:2]] ^ bw);
                tail(9);
            end
            gold[st_addr[c][15:2]] = bw;        // resync, so one bug is not reported forever
        end
    end

    dconf = m_req[0] === 1 && m_req[1] === 1 && d_addr[0][3:2] === d_addr[1][3:2];
    iconf = i_req[0] === 1 && i_req[1] === 1 && i_addr[0][2]   === i_addr[1][2];

    for(c = 0; c < 2; c = c + 1) begin
        t = cur_test[c];

        // ---- 2. X / Z on control signals
        if((^{d_req[c], d_rv[c], i_req[c], i_rv[c]}) === 1'bx || (d_req[c] === 1 && (^{d_gnt[c], 1'b0}) === 1'bx)
           || (d_req[c] === 1 && (^{d_addr[c], d_we[c], d_be[c]}) === 1'bx)) begin
            note_error(1, c);
            if(show(1)) begin
                head(1, c);
                $display("   data    : req=%b gnt=%b rvalid=%b we=%b be=%b addr=%h", d_req[c], d_gnt[c], d_rv[c], d_we[c], d_be[c], d_addr[c]);
                $display("   fetch   : req=%b gnt=%b rvalid=%b addr=%h", i_req[c], i_gnt[c], i_rv[c], i_addr[c]);
                tail(1);
            end
        end

        // ---- 3. reply side
        if(d_rv[c] === 1) begin
            if(!d_pend[c]) begin
                note_error(3, c);
                if(show(3)) begin head(3, c); $display("   decoder : state=%0s rdata=%h", st_name(dec_st[c]), d_rd[c]); tail(3); end
            end
            else if(!d_pwe[c]) begin
                m = mask(d_pbe[c]);
                if((d_rd[c] & m) !== (d_pexp[c] & m)) begin
                    bw  = bank_word(d_paddr[c]);
                    idx = ((bw & m) === (d_pexp[c] & m)) ? 7 : 8;
                    note_error(idx, c);
                    if(show(idx)) begin
                        head(idx, c);
                        $display("   load    : address %h (bank %0d, row %0d) be=%b", d_paddr[c], d_paddr[c][3:2], d_paddr[c][15:4], d_pbe[c]);
                        $display("   expected: %h   core got: %h   bank has: %h", d_pexp[c], d_rd[c], bw);
                        $display("   path    : bank %h -> interconnect %h -> decoder %h", bw, m_rd[c], d_rd[c]);
                        where_is(d_rd[c]);
                        tail(idx);
                    end
                end
            end
        end
        else if(d_pend[c] && cyc == d_pcyc[c] + 1) begin
            note_error(4, c);
            if(show(4)) begin
                head(4, c);
                $display("   request : address %h granted in cycle %0d", d_paddr[c], d_pcyc[c]);
                $display("   now     : interconnect rvalid=%b, decoder rvalid=%b, decoder state=%0s", m_rv[c], d_rv[c], st_name(dec_st[c]));
                tail(4);
            end
        end

        // ---- 4. request must stay the same until it is granted
        if(d_held[c]) begin
            if(d_req[c] !== 1 || d_addr[c] !== h_paddr[c] || d_we[c] !== h_pwe[c] || d_be[c] !== h_pbe[c]) begin
                note_error(2, c);
                if(show(2)) begin head(2, c); $display("   before  : addr %h we=%b be=%b", h_paddr[c], h_pwe[c], h_pbe[c]);
                    $display("   now     : req=%b addr %h we=%b be=%b", d_req[c], d_addr[c], d_we[c], d_be[c]); tail(2); end
            end
        end
        d_held[c]  = (d_req[c] === 1) && (d_gnt[c] !== 1);
        h_paddr[c] = d_addr[c]; h_pwe[c] = d_we[c]; h_pbe[c] = d_be[c];
        if(d_held[c]) s_wait = s_wait + 1;

        // ---- 5. routing in the decoder
        if(d_req[c] !== 1 && (m_req[c] === 1)) begin
            note_error(6, c);
            if(show(6)) begin head(6, c); $display("   dmem_req=1 although the core has no request (latch?)"); tail(6); end
        end
        else if(d_req[c] === 1 && d_gnt[c] === 1 && d_addr[c][31:16] == 0 && !(m_req[c] === 1 && m_gnt[c] === 1)) begin
            note_error(6, c);
            if(show(6)) begin head(6, c); $display("   core got gnt for %h, but dmem_req=%b dmem_gnt=%b", d_addr[c], m_req[c], m_gnt[c]); tail(6); end
        end
        else if(m_req[c] === 1 && d_addr[c][31:16] != 0) begin
            note_error(6, c);
            if(show(6)) begin head(6, c); $display("   address %h is not DMEM, but dmem_req=1", d_addr[c]); tail(6); end
        end

        // ---- 6. accepted request
        if(d_req[c] === 1 && d_gnt[c] === 1) begin
            last_progress = cyc;
            if(d_pend[c] && d_rv[c] !== 1) begin
                note_error(5, c);
                if(show(5)) begin head(5, c); $display("   pending : %h   new request: %h", d_paddr[c], d_addr[c]); tail(5); end
            end
            if(d_pend[c] && d_rv[c] === 1) s_overlap = s_overlap + 1;

            idx = d_addr[c][15:2];
            m   = mask(d_be[c]);
            d_pexp[c] = gold[idx];              // value a load must return
            if(d_we[c]) begin
                gold[idx]  = (gold[idx] & ~m) | (d_wd[c] & m);
                st_chk[c]  = 1; st_addr[c] = d_addr[c]; st_be[c] = d_be[c];
                s_st = s_st + 1; s_bankst[d_addr[c][3:2]] = s_bankst[d_addr[c][3:2]] + 1;
                nb = d_be[c][0] + d_be[c][1] + d_be[c][2] + d_be[c][3];
                if(nb == 1) s_byte = s_byte + 1; else if(nb == 2) s_half = s_half + 1;
                else if(nb == 3) s_partial = s_partial + 1; else s_word = s_word + 1;
            end
            else begin s_ld = s_ld + 1; s_bankld[d_addr[c][3:2]] = s_bankld[d_addr[c][3:2]] + 1; end

            idx = c*16 + (h_n[c] % 16);
            h_addr[idx] = d_addr[c]; h_data[idx] = d_we[c] ? d_wd[c] : 32'h0; h_be[idx] = d_be[c]; h_we[idx] = d_we[c]; h_cyc[idx] = cyc;
            h_n[c] = h_n[c] + 1;
            $fdisplay(trace, "%5d  %0d   %2d   %s  %h  %0d  %4d  %b  %h", cyc, c, t, d_we[c] ? "STORE" : "LOAD ",
                      d_addr[c], d_addr[c][3:2], d_addr[c][15:4], d_be[c], d_we[c] ? d_wd[c] : gold[d_addr[c][15:2]]);

            // ---- messages from the program (mailbox at 0xF000 / 0xF040)
            if(d_we[c] && d_addr[c][31:6] == ((32'hF000 + c*64) >> 6)) case(d_addr[c][5:0])
                6'd0: begin
                    t_cycles[c*16+t] = cyc - t_start[c*16+t];
                    t = d_wd[c][3:0];
                    cur_test[c] = t; reached[c*16+t] = 1; t_start[c*16+t] = cyc;
                    if(t <= NTEST) $display("cycle %5d  core%0d  test %2d  %0s", cyc, c, t, test_name(t));
                end
                6'd4:  mb_got[c]   = d_wd[c];
                6'd8:  mb_exp[c]   = d_wd[c];
                6'd12: mb_adr[c]   = d_wd[c];
                6'd16: mb_pc[c]    = d_wd[c];
                6'd20: begin
                    note_error(15, c);
                    if(show(15)) begin head(15, c);
                        $display("   program : got %h   expected %h   address/base %h   check called before pc %h", mb_got[c], mb_exp[c], mb_adr[c], mb_pc[c]);
                        history(c); tail(15); end
                end
                6'd24: finished[c] = 1;
                6'd28: mb_cause[c] = d_wd[c];
                6'd32: mb_epc[c]   = d_wd[c];
                6'd36: begin
                    note_error(16, c);
                    head(16, c); $display("   mcause  : %0d (1 = fetch fault, 2 = illegal instruction, 3 = ebreak)   mepc = %h", mb_cause[c], mb_epc[c]);
                    $display("   word there in the hex: %h", hexmem[mb_epc[c][11:2]]);
                    history(c); tail(16);
                end
                default: ;
            endcase
            d_pend[c] = 1; d_pwe[c] = d_we[c]; d_paddr[c] = d_addr[c]; d_pbe[c] = d_be[c]; d_pcyc[c] = cyc;
        end
        else if(d_rv[c] === 1) d_pend[c] = 0;

        // ---- 7. instruction fetch
        if(i_pend[c]) begin
            if(i_rv[c] !== 1) begin
                note_error(13, c);
                if(show(13)) begin head(13, c); $display("   fetch   : address %h", i_paddr[c]); tail(13); end
            end
            else if(i_rd[c] !== hexmem[i_paddr[c][11:2]]) begin
                note_error(12, c);
                if(show(12)) begin head(12, c);
                    $display("   fetch   : address %h (IMEM bank %0d, row %0d)", i_paddr[c], i_paddr[c][2], i_paddr[c][11:3]);
                    $display("   expected: %h   core got: %h", hexmem[i_paddr[c][11:2]], i_rd[c]); tail(12); end
            end
        end
        i_pend[c] = (i_req[c] === 1) && (i_gnt[c] === 1);
        if(i_pend[c]) begin i_paddr[c] = i_addr[c]; last_fetch[c] = i_addr[c]; s_ifetch = s_ifetch + 1; end
    end

    // ---- 8. both cores together
    if(dconf) begin
        s_dconf = s_dconf + 1;
        t_conf[cur_test[0]] = t_conf[cur_test[0]] + 1;
        if(m_gnt[0] === 1 && m_gnt[1] === 1) begin
            note_error(10, 0);
            if(show(10)) begin head(10, 0); $display("   core0 %h, core1 %h, both bank %0d", d_addr[0], d_addr[1], d_addr[0][3:2]); tail(10); end
        end
        if(d_addr[0][31:2] == d_addr[1][31:2]) s_samew = s_samew + 1;
    end
    for(c = 0; c < 2; c = c + 1) begin
        if(m_req[c] === 1 && m_gnt[c] !== 1) lost[c] = lost[c] + 1; else lost[c] = 0;
        if(lost[c] == 2) begin
            note_error(11, c);
            if(show(11)) begin head(11, c); $display("   core%0d waits for bank %0d, prio=%b", c, d_addr[c][3:2], dut.log_interconn.prio); tail(11); end
        end
    end
    if(iconf) begin
        s_iconf = s_iconf + 1;
        if(i_gnt[0] === 1 && i_gnt[1] === 1) begin
            note_error(14, 0);
            if(show(14)) begin head(14, 0); $display("   core0 %h, core1 %h", i_addr[0], i_addr[1]); tail(14); end
        end
    end

    // ---- 9. end of the run
    if(finished[0] && finished[1])              report;
    else if(err_cnt[16] > 0 && cyc > first_err_cyc + 200) report;
    else if(cyc - last_progress > HANG_LIM || cyc > 60000) begin
        note_error(17, finished[0] ? 1 : 0);
        head(17, finished[0] ? 1 : 0);
        $display("   no DMEM access for %0d cycles", cyc - last_progress);
        dump_state; tail(17);
        report;
    end
end

// ------------------------------------------------------------------ final report
integer uncovered = 0;
task cover_line(input string name, input integer n);
    begin
        $display("   %-44s %6d   %s", name, n, n > 0 ? "ok" : "NOT TESTED");
        if(n == 0) uncovered = uncovered + 1;
    end
endtask

function string verdict(input integer k);
    if(!reached[k])        verdict = "NOT RUN";
    else if(fails[k] > 0)  verdict = $sformatf("FAIL(%0d)", fails[k]);
    else                   verdict = "pass";
endfunction

task report;
    integer k, bad;
    begin
        $display("\n================================ REPORT ================================");
        $display("PART A  decoder + bridge : %0d accesses, %0d errors", u_bridge.n_done, u_bridge.errors);
        $display("PART B  full SoC         : %0d cycles, %0d errors\n", cyc, total_err);
        $display("   test                                  core0      core1     cycles  bank conflicts");
        for(k = 1; k <= NTEST; k = k + 1)
            $display("   %2d %-34s %-10s %-10s %5d  %5d", k, test_name(k), verdict(k), verdict(16+k), t_cycles[k], t_conf[k]);
        bad = 0;
        for(k = 0; k < NCODE; k = k + 1) if(err_cnt[k] > 0) begin
            if(bad == 0) $display("\nErrors by type:");
            bad = bad + 1;
            $display("   %6d x %0s\n              look at %0s", err_cnt[k], code_name(k), look_at(k));
        end
        $display("\nWas everything really tested?");
        cover_line("DMEM loads", s_ld);
        cover_line("word stores", s_word);
        cover_line("half-word stores (2 bytes)", s_half);
        cover_line("byte stores", s_byte);
        cover_line("3-byte stores (from misaligned words)", s_partial);
        cover_line("grant in the same cycle as a reply", s_overlap);
        cover_line("DMEM bank conflicts", s_dconf);
        cover_line("   of these, on the very same word", s_samew);
        cover_line("IMEM bank conflicts", s_iconf);
        for(k = 0; k < 4; k = k + 1) cover_line($sformatf("bank %0d accesses", k), s_bankst[k] + s_bankld[k]);
        cover_line("bridge: reads", u_bridge.n_rd);
        cover_line("bridge: writes", u_bridge.n_wr);
        cover_line("bridge: DMEM request blocked by bridge", u_bridge.n_block);
        $display("\nCore wait cycles on DMEM: %0d, instruction fetches: %0d", s_wait, s_ifetch);
        if(total_err == 0 && u_bridge.errors == 0 && uncovered == 0 && finished[0] && finished[1])
            $display("\n#################### ALL TESTS PASSED ####################\n");
        else begin
            $display("\n#################### FAILED ####################");
            if(first_err_cyc >= 0) $display("First SoC error in cycle %0d. Open trace.txt at that cycle, and fix that one first.", first_err_cyc);
            if(u_bridge.errors > 0) $display("PART A has errors: fix the decoder/bridge first.");
            $display("Send Claude this whole output (and trace.txt if asked).\n");
        end
        $fclose(trace);
        $finish;
    end
endtask

endmodule


// =====================================================================================
//  PART A : random test of decoder + master_slave (OBI to AXI-Lite bridge)
//  The DMEM model refuses grants at random. The AXI slave is slow at random.
// =====================================================================================
module tb_bridge_unit;

localparam N = 3000;

reg clk = 0, rst = 0;
always #5 clk = ~clk;

// core side
reg         req = 0, we = 0;
reg  [31:0] addr = 0, wdata = 0;
reg  [3:0]  be = 0;
wire        gnt, rvalid;
wire [31:0] rdata;
// decoder <-> dmem model
wire        dmem_req;
reg         dmem_ok = 1, dmem_rvalid = 0;
reg  [31:0] dmem_rdata = 0;
wire        dmem_gnt = dmem_req & dmem_ok;
// decoder <-> bridge
wire        br_req, br_gnt, br_rvalid, br_req_x, br_gnt_x;
assign #0.001 br_req = br_req_x;    // 1 ps, so that two always @(*) blocks that feed
assign #0.001 br_gnt = br_gnt_x;    // each other cannot loop forever in some simulators
wire [31:0] br_rdata;
// AXI-Lite
wire [31:0] AW_ADDR, W_DATA, AR_ADDR;
wire [3:0]  W_STRB;
wire        AW_VALID, W_VALID, B_READY, AR_VALID, R_READY;
reg         AW_READY = 0, W_READY = 0, B_VALID = 0, AR_READY = 0, R_VALID = 0;
reg  [31:0] R_DATA = 0;

decoder u_dec(
    .clk(clk), .rst(rst), .req(req), .addr(addr), .gnt(gnt), .rdata(rdata), .rvalid(rvalid),
    .dmem_gnt(dmem_gnt), .dmem_rvalid(dmem_rvalid), .dmem_rdata(dmem_rdata), .dmem_req(dmem_req),
    .bridge_gnt(br_gnt), .bridge_rvalid(br_rvalid), .bridge_rdata(br_rdata), .bridge_req(br_req_x));

master_slave u_bridge(
    .clk(clk), .rst(rst), .req(br_req), .addr(addr), .we(we), .be(be), .w_data(wdata),
    .r_valid(br_rvalid), .r_data(br_rdata), .gnt(br_gnt_x),
    .AW_ADDR(AW_ADDR), .AW_VALID(AW_VALID), .AW_READY(AW_READY),
    .W_DATA(W_DATA), .W_STRB(W_STRB), .W_VALID(W_VALID), .W_READY(W_READY),
    .B_READY(B_READY), .B_VALID(B_VALID), .B_RESP(2'b00),
    .AR_ADDR(AR_ADDR), .AR_VALID(AR_VALID), .AR_READY(AR_READY),
    .R_DATA(R_DATA), .R_RESP(2'b00), .R_VALID(R_VALID), .R_READY(R_READY));

// models: 64 words of DMEM, 64 words behind AXI, plus the correct copy of both
reg [31:0] dmem [0:63], axim [0:63], gold [0:127];
integer errors = 0, n_done = 0, n_sent = 0, n_rd = 0, n_wr = 0, n_block = 0, idle = 0, cyc = 0, quiet = 0;
reg     done = 0;

function [31:0] mask(input [3:0] b); mask = {{8{b[3]}},{8{b[2]}},{8{b[1]}},{8{b[0]}}}; endfunction

task err(input string msg, input string look);
    begin
        errors = errors + 1;
        if(errors <= 8) begin
            $display("\n[ERROR A] %0s", msg);
            $display("   when    : unit cycle %0d, access number %0d", cyc, n_done);
            $display("   core    : req=%b gnt=%b we=%b be=%b addr=%h wdata=%h | rvalid=%b rdata=%h", req, gnt, we, be, addr, wdata, rvalid, rdata);
            $display("   decoder : state=%0d dmem_req=%b dmem_gnt=%b bridge_req=%b bridge_gnt=%b", u_dec.current_state, dmem_req, dmem_gnt, br_req, br_gnt);
            $display("   bridge  : state=%b AW v%b r%b  W v%b r%b  B v%b r%b  AR v%b r%b  R v%b r%b", u_bridge.s_current,
                     AW_VALID, AW_READY, W_VALID, W_READY, B_VALID, B_READY, AR_VALID, AR_READY, R_VALID, R_READY);
            $display("   LOOK AT : %0s", look);
        end
    end
endtask

integer k;
initial begin
    for(k = 0; k < 64; k = k + 1) begin
        dmem[k] = 32'hD0000000 | k; gold[k]    = 32'hD0000000 | k;
        axim[k] = 32'hA0000000 | k; gold[64+k] = 32'hA0000000 | k;
    end
    $display("\n=========== PART A : decoder + bridge, %0d random accesses ===========", N);
    repeat(4) @(negedge clk);
    rst = 1;
end

// ---------------- memory and AXI slave, with random delays
reg        got_aw = 0, got_w = 0, got_ar = 0;
reg [31:0] s_aw = 0, s_w = 0, s_ar = 0;
reg [3:0]  s_st = 0;
integer    b_wait = 0, r_wait = 0, n_aw = 0, n_w = 0, n_b = 0;
reg [31:0] mm;

always @(posedge clk) if(rst) begin
    dmem_ok     <= ($urandom % 4) != 0;
    dmem_rvalid <= dmem_req && dmem_gnt;
    if(dmem_req && dmem_gnt) begin
        if(we) dmem[addr[7:2]] <= (dmem[addr[7:2]] & ~mask(be)) | (wdata & mask(be));
        else   dmem_rdata <= dmem[addr[7:2]];
    end
    else dmem_rdata <= 32'hDEADDEAD;            // stale data must never be used

    AW_READY <= ($urandom % 3) == 0;
    W_READY  <= ($urandom % 3) == 0;
    AR_READY <= ($urandom % 3) == 0;

    if(AW_VALID && AW_READY) begin
        if(got_aw) err("the bridge sent the same write address twice", "obi_axi_final.v: AW_C");
        got_aw <= 1; s_aw <= AW_ADDR; n_aw = n_aw + 1;
    end
    if(W_VALID && W_READY) begin
        if(got_w) err("the bridge sent the same write data twice", "obi_axi_final.v: W_C");
        got_w <= 1; s_w <= W_DATA; s_st <= W_STRB; n_w = n_w + 1; b_wait <= $urandom % 6;
    end
    if(got_aw && got_w && !B_VALID) begin
        if(b_wait > 0) b_wait <= b_wait - 1;
        else begin
            axim[s_aw[7:2]] <= (axim[s_aw[7:2]] & ~mask(s_st)) | (s_w & mask(s_st));
            B_VALID <= 1;
        end
    end
    if(B_VALID && B_READY) begin B_VALID <= 0; got_aw <= 0; got_w <= 0; n_b = n_b + 1; end

    if(AR_VALID && AR_READY) begin
        if(got_ar) err("the bridge sent the same read address twice", "obi_axi_final.v: SLAVE_BUSY read branch");
        got_ar <= 1; s_ar <= AR_ADDR; r_wait <= $urandom % 6;
    end
    if(got_ar && !R_VALID) begin
        if(r_wait > 0) r_wait <= r_wait - 1;
        else begin R_VALID <= 1; R_DATA <= axim[s_ar[7:2]]; end
    end
    if(R_VALID && R_READY) begin R_VALID <= 0; R_DATA <= 32'hDEADBEEF; got_ar <= 0; end
end

// ---------------- core model: random requests, next one straight after the grant
always @(posedge clk) if(rst) begin
    if(!req || gnt) begin
        if(n_sent < N && ($urandom % 5) != 0) begin
            req   <= 1;
            we    <= $urandom;
            be    <= ($urandom % 3) ? 4'hF : (($urandom % 15) + 1);
            wdata <= $urandom;
            addr  <= ($urandom % 2) ? {16'h0000, 8'h0, 2'b00, 6'h0} | (($urandom % 64) << 2)
                                    : 32'h4000_0000 | (($urandom % 3) << 16) | (($urandom % 64) << 2);
            n_sent = n_sent + 1;
        end
        else req <= 0;
    end
end

// ---------------- checks
reg        p = 0, p_we = 0, p_br = 0;  reg [31:0] p_exp = 0, p_addr = 0;  reg [3:0] p_be = 0;
reg        aw_h = 0, w_h = 0, ar_h = 0; reg [31:0] aw_p = 0, w_p = 0, ar_p = 0;
integer    ix;
always @(negedge clk) if(rst && !done) begin
    cyc = cyc + 1; quiet = quiet + 1;

    if(rvalid === 1) begin
        quiet = 0;
        if(!p) err("reply without a pending request", "decoder_final_final.v: reply part");
        else begin
            n_done = n_done + 1;
            if(!p_we && ((rdata ^ p_exp) & mask(p_be)) !== 0)
                err($sformatf("wrong load data from %0s address %h: expected %h, got %h", p_br ? "BRIDGE" : "DMEM", p_addr, p_exp, rdata),
                    p_br ? "decoder rdata mux, then obi_axi_final.v r_data/AR_ADDR" : "decoder rdata mux: it must use the state, not addr");
        end
    end
    if((^{gnt, rvalid, dmem_req, br_req, AW_VALID, W_VALID, AR_VALID, B_READY, R_READY}) === 1'bx)
        err("X on a control signal", "a signal without a default or without reset in the decoder or bridge");
    if(dmem_req === 1 && br_req === 1) err("request sent to DMEM and bridge together", "decoder_final_final.v: defaults");
    if(dmem_req === 1 && addr[31:16] != 0) err("peripheral address sent to DMEM", "decoder_final_final.v: addr compare or latch");
    if(br_req === 1 && addr[31:16] == 0)   err("DMEM address sent to the bridge", "decoder_final_final.v: addr compare or latch");
    if(gnt === 1 && req && !(dmem_req && dmem_gnt) && !(br_req && br_gnt))
        err("core got a grant that nobody gave", "decoder_final_final.v: gnt must be dmem_gnt or bridge_gnt");

    // AXI rule: VALID and its payload must stay until READY
    if(aw_h && !(AW_VALID && AW_ADDR === aw_p)) err("AW_VALID or AW_ADDR changed before AW_READY", "obi_axi_final.v: SLAVE_BUSY");
    if(w_h  && !(W_VALID  && W_DATA  === w_p))  err("W_VALID or W_DATA changed before W_READY",   "obi_axi_final.v: SLAVE_BUSY");
    if(ar_h && !(AR_VALID && AR_ADDR === ar_p)) err("AR_VALID or AR_ADDR changed before AR_READY", "obi_axi_final.v: SLAVE_BUSY");
    aw_h = AW_VALID && !AW_READY; aw_p = AW_ADDR;
    w_h  = W_VALID  && !W_READY;  w_p  = W_DATA;
    ar_h = AR_VALID && !AR_READY; ar_p = AR_ADDR;

    if(req && !gnt && p && p_br && !rvalid && addr[31:16] == 0) n_block = n_block + 1;

    if(req && gnt === 1) begin
        quiet = 0;
        if(p && rvalid !== 1) err("new request accepted while a reply is pending", "decoder_final_final.v: (IDEL || rvalid) condition");
        p_br = (addr[31:16] != 0);
        ix = (p_br ? 64 : 0) + addr[7:2];
        p = 1; p_we = we; p_be = be; p_addr = addr; p_exp = gold[ix];
        if(we) gold[ix] = (gold[ix] & ~mask(be)) | (wdata & mask(be));
        if(p_br) begin if(we) n_wr = n_wr + 1; else n_rd = n_rd + 1; end
    end
    else if(rvalid === 1) p = 0;

    if(quiet > 300) begin
        err(p ? "HANG: the reply never came" : "HANG: the request is never granted",
            p_br ? "obi_axi_final.v: stuck in the state printed above" : "decoder_final_final.v: stuck in the state printed above");
        finish_a;
    end
    else if(n_done == N) finish_a;
end

task finish_a;
    integer j;
    begin
        repeat(3) @(posedge clk);
        for(j = 0; j < 64; j = j + 1) begin
            if(dmem[j] !== gold[j])    err($sformatf("final DMEM word %0d is %h, expected %h", j, dmem[j], gold[j]), "decoder: a DMEM store was lost or doubled");
            if(axim[j] !== gold[64+j]) err($sformatf("final AXI word %0d is %h, expected %h", j, axim[j], gold[64+j]), "obi_axi_final.v: addr_q / w_data_q / be_q");
        end
        if(n_aw != n_wr || n_w != n_wr || n_b != n_wr)
            err($sformatf("%0d writes, but AW=%0d W=%0d B=%0d", n_wr, n_aw, n_w, n_b), "obi_axi_final.v: write handshakes");
        $display("PART A: %0d accesses done, %0d errors  ->  %0s", n_done, errors, errors == 0 ? "PASS" : "FAIL");
        done = 1;
    end
endtask

endmodule
