`timescale 1ns/1ps

module tb_adpcm_dma_sdram_full_capture;
  localparam IMA_BLOCK_ALIGN   = 256;
  localparam IMA_SAMPLES_BLOCK = 505;
`ifdef TEN_MIN_CAPTURE
  localparam TARGET_SAMPLES    = 9600000;
`else
  localparam TARGET_SAMPLES    = 128000;
`endif
  localparam EXPECTED_BLOCKS   = (TARGET_SAMPLES + IMA_SAMPLES_BLOCK - 1) / IMA_SAMPLES_BLOCK;
  localparam EXPECTED_BYTES    = EXPECTED_BLOCKS * IMA_BLOCK_ALIGN;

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

  reg [7:0] expected [0:EXPECTED_BYTES-1];
  integer expected_count = 0;
  integer sample_i;
  integer byte_i;
  integer block_i;
  integer mismatches;
  integer nonzero_count;
  integer block_nonzero;
  integer zero_blocks;
  integer timeout;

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

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      expected_count <= 0;
    end else if (capture_valid && capture_ready) begin
      if (expected_count < EXPECTED_BYTES)
        expected[expected_count] <= capture_data;
      expected_count <= expected_count + 1;
    end
  end

  initial begin
    repeat (8) @(posedge clk);
    rst_n = 1'b1;
    repeat (8) @(posedge clk);

    apb_write_dma(10'h000, 32'h00000007);
    apb_write_adpcm(10'h000, 32'h00000018);
    apb_write_adpcm(10'h000, 32'h00000001);

    for (sample_i = 0; sample_i < TARGET_SAMPLES; sample_i = sample_i + 1)
      send_pcm((16'h2000 + sample_i[15:0]) ^ {sample_i[7:0], sample_i[15:8]});

    apb_write_adpcm(10'h000, 32'h00000005);

    timeout = 0;
    while ((U_DMA.wr_block_count < EXPECTED_BLOCKS) && (timeout < 5000000)) begin
      timeout = timeout + 1;
      @(posedge clk);
    end
    if (U_DMA.wr_block_count < EXPECTED_BLOCKS) begin
      $display("Timeout waiting for DMA blocks: got=%0d expected=%0d bytes=%0d expected_stream=%0d",
               U_DMA.wr_block_count, EXPECTED_BLOCKS, U_DMA.wr_byte_addr, expected_count);
      $fatal(1);
    end
    repeat (20) @(posedge clk);

    if (expected_count != EXPECTED_BYTES) begin
      $display("Expected stream byte count mismatch: got=%0d expected=%0d",
               expected_count, EXPECTED_BYTES);
      $fatal(1);
    end
    if (U_DMA.wr_byte_addr != EXPECTED_BYTES) begin
      $display("DMA byte count mismatch: got=%0d expected=%0d",
               U_DMA.wr_byte_addr, EXPECTED_BYTES);
      $fatal(1);
    end

    mismatches = 0;
    nonzero_count = 0;
    zero_blocks = 0;
    for (block_i = 0; block_i < EXPECTED_BLOCKS; block_i = block_i + 1) begin
      block_nonzero = 0;
      for (byte_i = 0; byte_i < IMA_BLOCK_ALIGN; byte_i = byte_i + 1) begin
        if (U_SDRAM.sim_mem[(block_i * IMA_BLOCK_ALIGN) + byte_i] !==
            expected[(block_i * IMA_BLOCK_ALIGN) + byte_i]) begin
          mismatches = mismatches + 1;
          if (mismatches <= 16)
            $display("mismatch byte[%0d] block=%0d off=%0d sdram=%02x expected=%02x",
                     (block_i * IMA_BLOCK_ALIGN) + byte_i,
                     block_i,
                     byte_i,
                     U_SDRAM.sim_mem[(block_i * IMA_BLOCK_ALIGN) + byte_i],
                     expected[(block_i * IMA_BLOCK_ALIGN) + byte_i]);
        end
        if (U_SDRAM.sim_mem[(block_i * IMA_BLOCK_ALIGN) + byte_i] !== 8'h00) begin
          nonzero_count = nonzero_count + 1;
          block_nonzero = block_nonzero + 1;
        end
      end
      if (block_nonzero == 0) begin
        zero_blocks = zero_blocks + 1;
        $display("block %0d is all zero", block_i);
      end
    end

    if (mismatches != 0) begin
      $display("FULL_SDRAM_CAPTURE_FAIL mismatches=%0d", mismatches);
      $fatal(1);
    end
    if (zero_blocks != 0) begin
      $display("FULL_SDRAM_CAPTURE_FAIL zero_blocks=%0d", zero_blocks);
      $fatal(1);
    end
    if (dma_overflow || adpcm_overflow) begin
      $display("Unexpected overflow dma=%0b adpcm=%0b", dma_overflow, adpcm_overflow);
      $fatal(1);
    end

    $display("FULL_SDRAM_CAPTURE_PASS samples=%0d blocks=%0d bytes=%0d nonzero=%0d first=%02x last=%02x",
             TARGET_SAMPLES, U_DMA.wr_block_count, U_DMA.wr_byte_addr,
             nonzero_count, U_SDRAM.sim_mem[0], U_SDRAM.sim_mem[EXPECTED_BYTES-1]);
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
    .HSEL(dma_htrans[1]),
    .HREADY(1'b1),
    .HTRANS(dma_htrans),
    .HADDR(dma_haddr),
    .HWRITE(dma_hwrite),
    .HSIZE(dma_hsize),
    .HWDATA(dma_hwdata),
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
