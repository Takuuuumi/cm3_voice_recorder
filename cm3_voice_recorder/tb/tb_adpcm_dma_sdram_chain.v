`timescale 1ns/1ps

module tb_adpcm_dma_sdram_chain;
  reg clk = 1'b0;
  reg rst_n = 1'b0;

  reg         adpcm_psel = 1'b0;
  reg         dma_psel = 1'b0;
  reg  [11:2] paddr = 10'h0;
  reg         penable = 1'b0;
  reg         pwrite = 1'b0;
  reg  [31:0] pwdata = 32'h0;
  wire [31:0] adpcm_prdata;
  wire [31:0] dma_prdata;

  reg         pcm_valid = 1'b0;
  reg  [15:0] pcm_sample = 16'h0;
  wire        pcm_ready;
  wire        capture_valid;
  wire [7:0]  capture_data;
  wire        capture_last;
  wire        capture_ready;

  wire [31:0] dma_haddr;
  wire [1:0]  dma_htrans;
  wire        dma_hwrite;
  wire [2:0]  dma_hsize;
  wire [31:0] dma_hwdata;
  wire        hreadyout;
  wire [31:0] hrdata;
  wire [1:0]  hresp;
  wire        dma_overflow;
  wire        adpcm_overflow;

  reg         cpu_mode = 1'b0;
  reg         cpu_hsel = 1'b0;
  reg  [1:0]  cpu_htrans = 2'b00;
  reg  [31:0] cpu_haddr = 32'h0;
  reg  [2:0]  cpu_hsize = 3'b000;

  wire        hsel = cpu_mode ? cpu_hsel : dma_htrans[1];
  wire [1:0]  htrans = cpu_mode ? cpu_htrans : dma_htrans;
  wire [31:0] haddr = cpu_mode ? cpu_haddr : dma_haddr;
  wire        hwrite = cpu_mode ? 1'b0 : dma_hwrite;
  wire [2:0]  hsize = cpu_mode ? cpu_hsize : dma_hsize;
  wire [31:0] hwdata = dma_hwdata;

  wire [12:0] dram_addr;
  wire [1:0]  dram_ba;
  wire        dram_cas_n;
  wire        dram_cke;
  wire        dram_clk;
  wire        dram_cs_n;
  wire [15:0] dram_dq;
  wire        dram_ldqm;
  wire        dram_ras_n;
  wire        dram_udqm;
  wire        dram_we_n;

  integer i;
  integer nonzero_count;
  reg [31:0] read_data;

  always #5 clk = ~clk;

  task apb_write_adpcm;
    input [11:2] addr;
    input [31:0] data;
    begin
      @(posedge clk);
      adpcm_psel <= 1'b1;
      dma_psel <= 1'b0;
      paddr <= addr;
      pwrite <= 1'b1;
      pwdata <= data;
      penable <= 1'b0;
      @(posedge clk);
      penable <= 1'b1;
      @(posedge clk);
      adpcm_psel <= 1'b0;
      penable <= 1'b0;
      pwrite <= 1'b0;
    end
  endtask

  task apb_write_dma;
    input [11:2] addr;
    input [31:0] data;
    begin
      @(posedge clk);
      dma_psel <= 1'b1;
      adpcm_psel <= 1'b0;
      paddr <= addr;
      pwrite <= 1'b1;
      pwdata <= data;
      penable <= 1'b0;
      @(posedge clk);
      penable <= 1'b1;
      @(posedge clk);
      dma_psel <= 1'b0;
      penable <= 1'b0;
      pwrite <= 1'b0;
    end
  endtask

  task send_pcm;
    input [15:0] sample;
    begin
      @(posedge clk);
      while (!pcm_ready)
        @(posedge clk);
      pcm_sample <= sample;
      pcm_valid <= 1'b1;
      @(posedge clk);
      pcm_valid <= 1'b0;
    end
  endtask

  task cpu_read;
    input [31:0] addr;
    input [2:0] size;
    output [31:0] data;
    begin
      @(posedge clk);
      cpu_mode <= 1'b1;
      cpu_hsel <= 1'b1;
      cpu_htrans <= 2'b10;
      cpu_haddr <= addr;
      cpu_hsize <= size;
      @(posedge clk);
      cpu_hsel <= 1'b0;
      cpu_htrans <= 2'b00;
      @(posedge clk);
      data = hrdata;
      cpu_mode <= 1'b0;
    end
  endtask

  initial begin
    repeat (8) @(posedge clk);
    rst_n = 1'b1;
    repeat (8) @(posedge clk);

    apb_write_dma(10'h000, 32'h00000007);
    apb_write_adpcm(10'h000, 32'h00000018);
    apb_write_adpcm(10'h000, 32'h00000001);

    for (i = 0; i < 505; i = i + 1)
      send_pcm(16'h1234 + i[15:0]);

    while (U_DMA.wr_block_count < 16'd1)
      @(posedge clk);
    repeat (8) @(posedge clk);

    if (U_SDRAM.sim_mem[0] !== 8'h34 || U_SDRAM.sim_mem[1] !== 8'h12) begin
      $display("ADPCM header not written to SDRAM: %02x %02x",
               U_SDRAM.sim_mem[0], U_SDRAM.sim_mem[1]);
      $fatal(1);
    end

    nonzero_count = 0;
    for (i = 0; i < 256; i = i + 1)
      if (U_SDRAM.sim_mem[i] !== 8'h00)
        nonzero_count = nonzero_count + 1;

    if (nonzero_count < 8) begin
      $display("Too few non-zero bytes in SDRAM ADPCM block: %0d", nonzero_count);
      $fatal(1);
    end

    cpu_read(32'h2001_0000, 3'b000, read_data);
    if (read_data !== 32'h00000034) begin
      $display("CPU byte read 0 mismatch: %08x", read_data);
      $fatal(1);
    end

    cpu_read(32'h2001_0001, 3'b000, read_data);
    if (read_data !== 32'h00001200) begin
      $display("CPU byte read 1 mismatch: %08x", read_data);
      $fatal(1);
    end

    if (dma_overflow || adpcm_overflow) begin
      $display("Unexpected overflow dma=%0b adpcm=%0b", dma_overflow, adpcm_overflow);
      $fatal(1);
    end

    $display("ADPCM_DMA_SDRAM_CHAIN_PASS nonzero=%0d blocks=%0d bytes=%0d",
             nonzero_count, U_DMA.wr_block_count, U_DMA.wr_byte_addr);
    $finish;
  end

  apb_adpcm_ima U_ADPCM (
    .PCLK(clk),
    .PRESETn(rst_n),
    .PSEL(adpcm_psel),
    .PADDR(paddr),
    .PENABLE(penable),
    .PWRITE(pwrite),
    .PWDATA(pwdata),
    .PRDATA(adpcm_prdata),
    .PREADY(),
    .PSLVERR(),
    .CODE_VALID(),
    .STREAM_VALID(pcm_valid),
    .STREAM_SAMPLE(pcm_sample),
    .STREAM_READY(pcm_ready),
    .FIFO_BLOCKS(),
    .OVERFLOW(adpcm_overflow),
    .CAPTURE_VALID(capture_valid),
    .CAPTURE_DATA(capture_data),
    .CAPTURE_LAST(capture_last),
    .CAPTURE_READY(capture_ready)
  );

  apb_audio_dma_master U_DMA (
    .PCLK(clk),
    .PRESETn(rst_n),
    .PSEL(dma_psel),
    .PADDR(paddr),
    .PENABLE(penable),
    .PWRITE(pwrite),
    .PWDATA(pwdata),
    .PRDATA(dma_prdata),
    .PREADY(),
    .PSLVERR(),
    .STREAM_VALID(capture_valid),
    .STREAM_DATA(capture_data),
    .STREAM_LAST(capture_last),
    .STREAM_READY(capture_ready),
    .OVERFLOW(dma_overflow),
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
    .HRUSER(32'h0)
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
