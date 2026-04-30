`timescale 1ns/1ps

module tb_dma_sdram_controller_byte_path;
  reg clk = 1'b0;
  reg rst_n = 1'b0;

  reg        psel = 1'b0;
  reg        penable = 1'b0;
  reg        pwrite = 1'b0;
  reg [11:2] paddr = 10'd0;
  reg [31:0] pwdata = 32'd0;
  wire [31:0] prdata;

  reg        stream_valid = 1'b0;
  reg [7:0]  stream_data = 8'd0;
  reg        stream_last = 1'b0;
  wire       stream_ready;
  wire       overflow;

  wire [31:0] dma_haddr;
  wire [1:0]  dma_htrans;
  wire        dma_hwrite;
  wire [2:0]  dma_hsize;
  wire [31:0] dma_hwdata;
  wire        hreadyout;
  wire [31:0] hrdata;
  wire [1:0]  hresp;

  reg         cpu_mode = 1'b0;
  reg         cpu_hsel = 1'b0;
  reg [1:0]   cpu_htrans = 2'b00;
  reg [31:0]  cpu_haddr = 32'd0;
  reg         cpu_hwrite = 1'b0;
  reg [2:0]   cpu_hsize = 3'b000;
  reg [31:0]  cpu_hwdata = 32'd0;

  wire        hsel   = cpu_mode ? cpu_hsel   : dma_htrans[1];
  wire [1:0]  htrans = cpu_mode ? cpu_htrans : dma_htrans;
  wire [31:0] haddr  = cpu_mode ? cpu_haddr  : dma_haddr;
  wire        hwrite = cpu_mode ? cpu_hwrite : dma_hwrite;
  wire [2:0]  hsize  = cpu_mode ? cpu_hsize  : dma_hsize;
  wire [31:0] hwdata = cpu_mode ? cpu_hwdata : dma_hwdata;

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
  integer mismatches;
  reg [31:0] got;
  reg [31:0] exp;
  reg [7:0] exp_b0;
  reg [7:0] exp_b1;
  reg [7:0] exp_b2;
  reg [7:0] exp_b3;

  always #5 clk = ~clk;

  task apb_write;
    input [11:2] addr;
    input [31:0] data;
    begin
      @(posedge clk);
      psel <= 1'b1;
      penable <= 1'b0;
      pwrite <= 1'b1;
      paddr <= addr;
      pwdata <= data;
      @(posedge clk);
      penable <= 1'b1;
      @(posedge clk);
      psel <= 1'b0;
      penable <= 1'b0;
      pwrite <= 1'b0;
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
      cpu_mode <= 1'b1;
      cpu_hsel <= 1'b1;
      cpu_htrans <= 2'b10;
      cpu_hwrite <= 1'b0;
      cpu_hsize <= 3'b010;
      cpu_haddr <= addr;
      @(posedge clk);
      cpu_hsel <= 1'b0;
      cpu_htrans <= 2'b00;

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
      cpu_mode <= 1'b0;
    end
  endtask

  initial begin
    repeat (8) @(posedge clk);
    rst_n = 1'b1;

    repeat (5000) @(posedge clk);
    apb_write(10'h000, 32'h0000_0007);

    for (i = 0; i < 512; i = i + 1) begin
      @(posedge clk);
      stream_valid <= 1'b1;
      stream_data <= i[7:0];
      stream_last <= (i == 511);
      while (!stream_ready)
        @(posedge clk);
      @(posedge clk);
      stream_valid <= 1'b0;
      stream_last <= 1'b0;
    end

    repeat (2000) @(posedge clk);

    mismatches = 0;
    for (i = 0; i < 128; i = i + 1) begin
      exp_b0 = (i * 4 + 0) & 8'hff;
      exp_b1 = (i * 4 + 1) & 8'hff;
      exp_b2 = (i * 4 + 2) & 8'hff;
      exp_b3 = (i * 4 + 3) & 8'hff;
      exp = {exp_b3, exp_b2, exp_b1, exp_b0};
      ahb_read_word(32'h2001_0000 + (i * 4), got);
      if (got !== exp) begin
        if (mismatches < 12)
          $display("DMA_REAL_SDRAM_MISMATCH word[%0d] got=%08x exp=%08x", i, got, exp);
        mismatches = mismatches + 1;
      end
    end

    if (mismatches != 0 || overflow) begin
      $display("DMA_SDRAM_CONTROLLER_BYTE_PATH_FAIL mismatches=%0d overflow=%0b", mismatches, overflow);
      $fatal(1);
    end

    $display("DMA_SDRAM_CONTROLLER_BYTE_PATH_PASS bytes=512 words=128");
    $finish;
  end

  apb_audio_dma_master U_DMA (
    .PCLK(clk),
    .PRESETn(rst_n),
    .PSEL(psel),
    .PADDR(paddr),
    .PENABLE(penable),
    .PWRITE(pwrite),
    .PWDATA(pwdata),
    .PRDATA(prdata),
    .PREADY(),
    .PSLVERR(),
    .STREAM_VALID(stream_valid),
    .STREAM_DATA(stream_data),
    .STREAM_LAST(stream_last),
    .STREAM_READY(stream_ready),
    .OVERFLOW(overflow),
    .HADDR(dma_haddr),
    .HTRANS(dma_htrans),
    .HWRITE(dma_hwrite),
    .HSIZE(dma_hsize),
    .HBURST(),
    .HPROT(),
    .HMASTER(),
    .HWDATA(dma_hwdata),
    .HMASTLOCK(),
    .HAUSER(),
    .HWUSER(),
    .HREADYOUT(hreadyout),
    .HRESP(hresp),
    .HRDATA(hrdata),
    .HRUSER(32'd0)
  );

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

  simple_sdram16_model_dma U_MODEL (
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

module simple_sdram16_model_dma (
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
  reg [15:0] mem [0:65535];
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
    for (i = 0; i < 65536; i = i + 1)
      mem[i] = 16'h0000;
  end

  function integer word_index;
    input [1:0] bank;
    input [12:0] row;
    input [12:0] col_addr;
    begin
      word_index = {bank[1], row[2:0], bank[0], col_addr[9:0]};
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
          if (!dqm[0])
            mem[index][7:0] <= dq[7:0];
          if (!dqm[1])
            mem[index][15:8] <= dq[15:8];
        end
        3'b101: begin
          index = word_index(ba, active_row[ba], addr);
          read_pipe_data[1] <= mem[index];
          read_pipe_valid[1] <= 1'b1;
        end
        default: begin
        end
      endcase
    end
  end
endmodule
