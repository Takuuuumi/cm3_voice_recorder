`timescale 1ns/1ps

module tb_ahb_sdram_controller_selftest;
  reg         clk = 1'b0;
  reg         rst_n = 1'b0;
  reg         hsel = 1'b0;
  reg  [1:0]  htrans = 2'b00;
  reg  [31:0] haddr = 32'h0;
  reg         hwrite = 1'b0;
  reg  [2:0]  hsize = 3'b000;
  reg  [31:0] hwdata = 32'h0;
  wire [31:0] hrdata;
  wire        hreadyout;
  wire [1:0]  hresp;

  wire [12:0] dram_addr;
  wire [1:0]  dram_ba;
  wire        dram_cas_n;
  wire        dram_cke;
  wire        dram_clk;
  wire        dram_cs_n;
  tri  [15:0] dram_dq;
  wire        dram_ldqm;
  wire        dram_ras_n;
  wire        dram_udqm;
  wire        dram_we_n;

  integer i;
  integer errors;
  reg [31:0] got;
  reg [31:0] exp;

  always #5 clk = ~clk;

  task ahb_write_word;
    input [31:0] addr;
    input [31:0] data;
    integer timeout;
    begin
      timeout = 0;
      while (!hreadyout && timeout < 10000) begin
        timeout = timeout + 1;
        @(posedge clk);
      end
      if (!hreadyout) begin
        $display("AHB not ready before word write addr=%08x", addr);
        $fatal(1);
      end

      @(posedge clk);
      hsel <= 1'b1;
      htrans <= 2'b10;
      hwrite <= 1'b1;
      hsize <= 3'b010;
      haddr <= addr;
      hwdata <= 32'h0;
      @(negedge clk);
      hwdata <= data;
      @(posedge clk);
      hsel <= 1'b0;
      htrans <= 2'b00;
      hwrite <= 1'b0;

      @(posedge clk);
      timeout = 0;
      while (!hreadyout && timeout < 10000) begin
        timeout = timeout + 1;
        @(posedge clk);
      end
      if (!hreadyout) begin
        $display("AHB word write timeout addr=%08x", addr);
        $fatal(1);
      end
      @(posedge clk);
      hwdata <= 32'h0;
    end
  endtask

  task ahb_read_word;
    input [31:0] addr;
    output [31:0] data;
    integer timeout;
    begin
      timeout = 0;
      while (!hreadyout && timeout < 10000) begin
        timeout = timeout + 1;
        @(posedge clk);
      end
      if (!hreadyout) begin
        $display("AHB not ready before word read addr=%08x", addr);
        $fatal(1);
      end

      @(posedge clk);
      hsel <= 1'b1;
      htrans <= 2'b10;
      hwrite <= 1'b0;
      hsize <= 3'b010;
      haddr <= addr;
      @(posedge clk);
      hsel <= 1'b0;
      htrans <= 2'b00;

      @(posedge clk);
      timeout = 0;
      while (!hreadyout && timeout < 10000) begin
        timeout = timeout + 1;
        @(posedge clk);
      end
      if (!hreadyout) begin
        $display("AHB word read timeout addr=%08x", addr);
        $fatal(1);
      end
      #1;
      data = hrdata;
    end
  endtask

  task ahb_read_word_back_to_back;
    input [31:0] addr0;
    input [31:0] addr1;
    output [31:0] data0;
    output [31:0] data1;
    integer timeout;
    begin
      timeout = 0;
      while (!hreadyout && timeout < 10000) begin
        timeout = timeout + 1;
        @(posedge clk);
      end
      if (!hreadyout) begin
        $display("AHB not ready before back-to-back read addr0=%08x addr1=%08x", addr0, addr1);
        $fatal(1);
      end

      @(posedge clk);
      hsel <= 1'b1;
      htrans <= 2'b10;
      hwrite <= 1'b0;
      hsize <= 3'b010;
      haddr <= addr0;
      @(posedge clk);
      hsel <= 1'b0;
      htrans <= 2'b00;

      @(posedge clk);
      timeout = 0;
      while (!hreadyout && timeout < 10000) begin
        timeout = timeout + 1;
        @(posedge clk);
      end
      if (!hreadyout) begin
        $display("AHB first back-to-back read timeout addr0=%08x", addr0);
        $fatal(1);
      end

      #1;
      data0 = hrdata;
      hsel <= 1'b1;
      htrans <= 2'b10;
      hwrite <= 1'b0;
      hsize <= 3'b010;
      haddr <= addr1;
      @(posedge clk);
      hsel <= 1'b0;
      htrans <= 2'b00;

      @(posedge clk);
      timeout = 0;
      while (!hreadyout && timeout < 10000) begin
        timeout = timeout + 1;
        @(posedge clk);
      end
      if (!hreadyout) begin
        $display("AHB second back-to-back read timeout addr1=%08x", addr1);
        $fatal(1);
      end
      #1;
      data1 = hrdata;
    end
  endtask

  initial begin
    repeat (8) @(posedge clk);
    rst_n = 1'b1;

    repeat (5000) @(posedge clk);

    errors = 0;
    for (i = 0; i < 1024; i = i + 1) begin
      exp = 32'ha5000000 ^ (i * 32'h00010203);
      ahb_write_word(32'h2001_0000 + (i * 4), exp);
    end

    for (i = 0; i < 1024; i = i + 1) begin
      exp = 32'ha5000000 ^ (i * 32'h00010203);
      ahb_read_word(32'h2001_0000 + (i * 4), got);
      if (got !== exp) begin
        if (errors < 16)
          $display("SELFTEST MISMATCH A[%0d] got=%08x exp=%08x", i, got, exp);
        errors = errors + 1;
      end
    end

    for (i = 0; i < 1024; i = i + 1) begin
      exp = 32'h5a000000 ^ (i * 32'h01020304);
      ahb_write_word(32'h2001_0000 + (i * 4), exp);
    end

    for (i = 0; i < 1024; i = i + 1) begin
      exp = 32'h5a000000 ^ (i * 32'h01020304);
      ahb_read_word(32'h2001_0000 + (i * 4), got);
      if (got !== exp) begin
        if (errors < 16)
          $display("SELFTEST MISMATCH B[%0d] got=%08x exp=%08x", i, got, exp);
        errors = errors + 1;
      end
    end

    ahb_write_word(32'h204b_3ffc, 32'h1357_9bdf);
    ahb_read_word(32'h204b_3ffc, got);
    if (got !== 32'h1357_9bdf) begin
      $display("SELFTEST MISMATCH HIGH_MID got=%08x exp=13579bdf", got);
      errors = errors + 1;
    end

    ahb_write_word(32'h2080_fffc, 32'h2468_ace0);
    ahb_read_word(32'h2080_fffc, got);
    if (got !== 32'h2468_ace0) begin
      $display("SELFTEST MISMATCH HIGH_END got=%08x exp=2468ace0", got);
      errors = errors + 1;
    end

    ahb_write_word(32'h204b_3ff8, 32'h89ab_cdef);
    ahb_write_word(32'h2080_fffc, 32'h7654_3210);
    ahb_read_word_back_to_back(32'h204b_3ff8, 32'h2080_fffc, got, exp);
    if (got !== 32'h89ab_cdef) begin
      $display("SELFTEST MISMATCH B2B0 got=%08x exp=89abcdef", got);
      errors = errors + 1;
    end
    if (exp !== 32'h7654_3210) begin
      $display("SELFTEST MISMATCH B2B1 got=%08x exp=76543210", exp);
      errors = errors + 1;
    end

    if (errors != 0) begin
      $display("AHB_SDRAM_CONTROLLER_SELFTEST_FAIL errors=%0d", errors);
      $fatal(1);
    end

    $display("AHB_SDRAM_CONTROLLER_SELFTEST_PASS words=1024 high_boundary=2 back_to_back=1");
    $finish;
  end

`ifdef AHB_SDRAM_SELFTEST_DEBUG
  always @(posedge clk) begin
    if (U_SDRAM.U_SDRAM_CTRL.rd_strobe ||
        U_SDRAM.U_SDRAM_CTRL.za_valid ||
        U_SDRAM.U_SDRAM_CTRL.avs_readdatavalid ||
        (U_SDRAM.state == U_SDRAM.S_WAIT_LO) ||
        (U_SDRAM.state == U_SDRAM.S_WAIT_HI) ||
        (U_SDRAM.state == U_SDRAM.S_READ_DONE)) begin
      $display("DBG t=%0t slave_state=%0d ready=%b hrdata=%08x rd_strobe=%b za_valid=%b za_data=%04x dq=%04x",
               $time, U_SDRAM.state, hreadyout, hrdata,
               U_SDRAM.U_SDRAM_CTRL.rd_strobe,
               U_SDRAM.U_SDRAM_CTRL.za_valid,
               U_SDRAM.U_SDRAM_CTRL.za_data,
               dram_dq);
    end
  end
`endif

  ahb_sdram_slave U_SDRAM (
    .HCLK(clk),
    .HRESETn(rst_n),
    .HSEL(hsel),
    .HREADY(1'b1),
    .HTRANS(htrans),
    .HADDR(haddr),
    .HWRITE(hwrite),
    .HSIZE(hsize),
    .HWDATA(hwdata),
    .HRDATA(hrdata),
    .HREADYOUT(hreadyout),
    .HRESP(hresp),
    .DRAM_ADDR(dram_addr),
    .DRAM_BA(dram_ba),
    .DRAM_CAS_N(dram_cas_n),
    .DRAM_CKE(dram_cke),
    .DRAM_CLK(dram_clk),
    .DRAM_CS_N(dram_cs_n),
    .DRAM_DQ(dram_dq),
    .DRAM_LDQM(dram_ldqm),
    .DRAM_RAS_N(dram_ras_n),
    .DRAM_UDQM(dram_udqm),
    .DRAM_WE_N(dram_we_n)
  );

  simple_sdram16_model U_MODEL (
    .clk(dram_clk),
    .cke(dram_cke),
    .cs_n(dram_cs_n),
    .ras_n(dram_ras_n),
    .cas_n(dram_cas_n),
    .we_n(dram_we_n),
    .ba(dram_ba),
    .addr(dram_addr),
    .dqm({dram_udqm, dram_ldqm}),
    .dq(dram_dq)
  );
endmodule

module simple_sdram16_model (
  input  wire        clk,
  input  wire        cke,
  input  wire        cs_n,
  input  wire        ras_n,
  input  wire        cas_n,
  input  wire        we_n,
  input  wire [1:0]  ba,
  input  wire [12:0] addr,
  input  wire [1:0]  dqm,
  inout  wire [15:0] dq
);
  reg [12:0] active_row [0:3];
  reg [15:0] mem [0:4194303];
  reg [15:0] dq_out = 16'h0000;
  reg        dq_oe = 1'b0;
  reg [2:0]  dq_hold_count = 3'd0;
  reg [15:0] read_pipe_data [0:3];
  reg [3:0]  read_pipe_valid = 4'b0000;
  integer i;
  integer p;
  integer index;

  assign dq = dq_oe ? dq_out : 16'hzzzz;

  initial begin
    for (i = 0; i < 4; i = i + 1)
      active_row[i] = 13'h0000;
    for (i = 0; i < 4; i = i + 1)
      read_pipe_data[i] = 16'h0000;
  end

  function integer word_index;
    input [1:0] bank;
    input [12:0] row;
    input [12:0] col_addr;
    begin
      word_index = {row[10:0], bank[0], col_addr[9:0]};
    end
  endfunction

  always @(negedge clk) begin
    if (read_pipe_valid[0]) begin
      dq_oe <= 1'b1;
      dq_out <= read_pipe_data[0];
      dq_hold_count <= 3'd2;
    end else if (dq_hold_count != 3'd0) begin
      dq_oe <= 1'b1;
      dq_hold_count <= dq_hold_count - 3'd1;
    end else begin
      dq_oe <= 1'b0;
    end
    for (p = 0; p < 3; p = p + 1) begin
      read_pipe_valid[p] <= read_pipe_valid[p + 1];
      read_pipe_data[p] <= read_pipe_data[p + 1];
    end
    read_pipe_valid[3] <= 1'b0;
    read_pipe_data[3] <= 16'h0000;

    if (cke && !cs_n) begin
      case ({ras_n, cas_n, we_n})
        3'b011: begin
          active_row[ba] <= addr;
        end
        3'b100: begin
          index = word_index(ba, active_row[ba], addr);
`ifdef SDRAM_MODEL_DEBUG
          if (index < 16)
            $display("SDRAM_MODEL_WRITE index=%0d dq=%04x dqm=%02b", index, dq, dqm);
`endif
          if (!dqm[0])
            mem[index][7:0] <= dq[7:0];
          if (!dqm[1])
            mem[index][15:8] <= dq[15:8];
        end
        3'b101: begin
          index = word_index(ba, active_row[ba], addr);
`ifdef SDRAM_MODEL_DEBUG
          if (index < 16)
            $display("SDRAM_MODEL_READ index=%0d data=%04x", index, mem[index]);
`endif
          read_pipe_data[1] <= mem[index];
          read_pipe_valid[1] <= 1'b1;
        end
        default: begin
        end
      endcase
    end
  end
endmodule
