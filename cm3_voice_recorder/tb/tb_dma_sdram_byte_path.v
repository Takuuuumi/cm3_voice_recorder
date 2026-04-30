`timescale 1ns/1ps

module tb_dma_sdram_byte_path;
  reg clk;
  reg rst_n;

  reg        psel;
  reg        penable;
  reg        pwrite;
  reg [11:2] paddr;
  reg [31:0] pwdata;
  wire [31:0] prdata;

  reg        stream_valid;
  reg [7:0]  stream_data;
  reg        stream_last;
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

  reg         cpu_mode;
  reg         cpu_hsel;
  reg [1:0]   cpu_htrans;
  reg [31:0]  cpu_haddr;
  reg         cpu_hwrite;
  reg [2:0]   cpu_hsize;
  reg [31:0]  cpu_hwdata;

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
  wire [15:0] dram_dq;
  wire        dram_ldqm;
  wire        dram_ras_n;
  wire        dram_udqm;
  wire        dram_we_n;

  integer i;
  integer mismatches;

  initial clk = 1'b0;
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

  task cpu_read;
    input [31:0] addr;
    input [2:0] size;
    output [31:0] data;
    begin
      @(posedge clk);
      cpu_mode <= 1'b1;
      cpu_hsel <= 1'b1;
      cpu_htrans <= 2'b10;
      cpu_hwrite <= 1'b0;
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

  reg [31:0] read_word;

  initial begin
    rst_n = 1'b0;
    psel = 1'b0;
    penable = 1'b0;
    pwrite = 1'b0;
    paddr = 10'd0;
    pwdata = 32'd0;
    stream_valid = 1'b0;
    stream_data = 8'd0;
    stream_last = 1'b0;
    cpu_mode = 1'b0;
    cpu_hsel = 1'b0;
    cpu_htrans = 2'b00;
    cpu_haddr = 32'd0;
    cpu_hwrite = 1'b0;
    cpu_hsize = 3'b000;
    cpu_hwdata = 32'd0;
    repeat (5) @(posedge clk);
    rst_n = 1'b1;
    repeat (5) @(posedge clk);

    apb_write(10'h000, 32'h0000_0007);

    for (i = 0; i < 256; i = i + 1) begin
      @(posedge clk);
      while (!stream_ready)
        @(posedge clk);
      stream_valid <= 1'b1;
      stream_data <= i[7:0];
      stream_last <= (i == 255);
      @(posedge clk);
      stream_valid <= 1'b0;
      stream_last <= 1'b0;
    end

    repeat (10) @(posedge clk);
    mismatches = 0;
    for (i = 0; i < 256; i = i + 1) begin
      if (U_SDRAM.sim_mem[i] !== i[7:0]) begin
        mismatches = mismatches + 1;
        if (mismatches < 8)
          $display("mismatch sim_mem[%0d]=%02x expected=%02x", i, U_SDRAM.sim_mem[i], i[7:0]);
      end
    end

    cpu_read(32'h2001_0000, 3'b010, read_word);
    if (read_word !== 32'h0302_0100) begin
      $display("ERROR: word read returned %08x", read_word);
      mismatches = mismatches + 1;
    end

    cpu_read(32'h2001_0001, 3'b000, read_word);
    if (read_word !== 32'h0000_0100) begin
      $display("ERROR: byte read returned %08x", read_word);
      mismatches = mismatches + 1;
    end

    if ((mismatches == 0) && !overflow)
      $display("DMA_SDRAM_BYTE_PATH_PASS");
    else
      $fatal(1, "DMA_SDRAM_BYTE_PATH_FAIL mismatches=%0d overflow=%0b", mismatches, overflow);
    #100;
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
