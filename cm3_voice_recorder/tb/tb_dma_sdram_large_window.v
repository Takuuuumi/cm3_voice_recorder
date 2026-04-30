`timescale 1ns/1ps

module tb_dma_sdram_large_window;
  reg clk = 1'b0;
  reg rst_n = 1'b0;

  reg        psel = 1'b0;
  reg        penable = 1'b0;
  reg        pwrite = 1'b0;
  reg [11:2] paddr = 10'd0;
  reg [31:0] pwdata = 32'd0;
  wire [31:0] prdata;

  reg        stream_valid = 1'b0;
  reg [7:0]  stream_data = 8'h00;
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

  integer mismatches;
  reg [31:0] got;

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

  task apb_read;
    input [11:2] addr;
    output [31:0] data;
    begin
      @(posedge clk);
      psel <= 1'b1;
      penable <= 1'b0;
      pwrite <= 1'b0;
      paddr <= addr;
      @(posedge clk);
      penable <= 1'b1;
      #1 data = prdata;
      @(posedge clk);
      psel <= 1'b0;
      penable <= 1'b0;
    end
  endtask

  task stream_byte;
    input [7:0] data;
    input last;
    begin
      @(posedge clk);
      stream_valid <= 1'b1;
      stream_data <= data;
      stream_last <= last;
      while (!stream_ready)
        @(posedge clk);
      @(posedge clk);
      stream_valid <= 1'b0;
      stream_last <= 1'b0;
    end
  endtask

  task ahb_read_word;
    input [31:0] addr;
    output [31:0] data;
    begin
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
      #1 data = hrdata;
      cpu_mode <= 1'b0;
    end
  endtask

  task check_dma_at;
    input [23:0] byte_offset;
    input [31:0] data_word;
    begin
      force U_DMA.wr_byte_addr = byte_offset;
      @(posedge clk);
      release U_DMA.wr_byte_addr;
      stream_byte(data_word[7:0], 1'b0);
      stream_byte(data_word[15:8], 1'b0);
      stream_byte(data_word[23:16], 1'b0);
      stream_byte(data_word[31:24], 1'b1);
      repeat (4) @(posedge clk);
      ahb_read_word(32'h2001_0000 + {8'h00, byte_offset}, got);
      if (got !== data_word) begin
        $display("DMA_LARGE_WINDOW_MISMATCH offset=%06x got=%08x exp=%08x",
                 byte_offset, got, data_word);
        mismatches = mismatches + 1;
      end
    end
  endtask

  initial begin
    repeat (8) @(posedge clk);
    rst_n = 1'b1;
    repeat (8) @(posedge clk);

    mismatches = 0;
    apb_write(10'h000, 32'h0000_0007);
    apb_read(10'h003, got);
    if (got !== 32'd8388608) begin
      $display("DMA_CAPACITY_MISMATCH got=%0d exp=8388608", got);
      mismatches = mismatches + 1;
    end

    check_dma_at(24'h000000, 32'h1122_3344);
    check_dma_at(24'h00fffc, 32'h5566_7788);
    check_dma_at(24'h0ffffc, 32'h99aa_bbcc);
    check_dma_at(24'h4a3ffc, 32'hddee_ff00);
    check_dma_at(24'h7ffff8, 32'h1357_9bdf);

    force U_DMA.wr_byte_addr = 24'd8388608;
    stream_valid <= 1'b1;
    stream_data <= 8'ha5;
    repeat (4) @(posedge clk);
    stream_valid <= 1'b0;
    if (!overflow || stream_ready) begin
      $display("DMA_FULL_OVERFLOW_FAIL overflow=%0b ready=%0b", overflow, stream_ready);
      mismatches = mismatches + 1;
    end

    if (mismatches != 0) begin
      $display("DMA_SDRAM_LARGE_WINDOW_FAIL mismatches=%0d", mismatches);
      $fatal(1);
    end

    $display("DMA_SDRAM_LARGE_WINDOW_PASS capacity=8388608 boundary_writes=5");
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
endmodule
