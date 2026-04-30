`timescale 1ns/1ps

module tb_i2s_adpcm_dma_sdram_chain;
  localparam IMA_BLOCK_ALIGN   = 256;
  localparam IMA_SAMPLES_BLOCK = 505;

  reg clk = 1'b0;
  reg rst_n = 1'b0;

  reg         i2s_psel = 1'b0;
  reg         adpcm_psel = 1'b0;
  reg         dma_psel = 1'b0;
  reg  [11:2] paddr = 10'h0;
  reg         penable = 1'b0;
  reg         pwrite = 1'b0;
  reg  [31:0] pwdata = 32'h0;
  wire [31:0] i2s_prdata;
  wire [31:0] adpcm_prdata;
  wire [31:0] dma_prdata;

  reg         mic_sd = 1'b0;
  wire        mic_sck;
  wire        mic_ws;
  wire        pcm_valid;
  wire [15:0] pcm_sample;
  wire        pcm_ready;
  wire        i2s_overflow;

  wire        capture_valid;
  wire [7:0]  capture_data;
  wire        capture_last;
  wire        capture_ready;
  wire        adpcm_overflow;

  wire [31:0] dma_haddr;
  wire [1:0]  dma_htrans;
  wire        dma_hwrite;
  wire [2:0]  dma_hsize;
  wire [31:0] dma_hwdata;
  wire        hreadyout;
  wire [31:0] hrdata;
  wire [1:0]  hresp;
  wire        dma_overflow;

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

  reg [7:0] expected [0:IMA_BLOCK_ALIGN-1];
  integer expected_count = 0;
  integer pcm_count = 0;
  integer pcm_nonzero = 0;
  integer mismatches;
  integer nonzero_count;
  integer timeout;
  integer i;

  always #5 clk = ~clk;

  task apb_idle;
    begin
      i2s_psel   <= 1'b0;
      adpcm_psel <= 1'b0;
      dma_psel   <= 1'b0;
      paddr      <= 10'h0;
      penable    <= 1'b0;
      pwrite     <= 1'b0;
      pwdata     <= 32'h0;
    end
  endtask

  task apb_write_i2s;
    input [11:2] addr;
    input [31:0] data;
    begin
      @(posedge clk);
      apb_idle();
      i2s_psel <= 1'b1;
      paddr    <= addr;
      pwrite   <= 1'b1;
      pwdata   <= data;
      @(posedge clk);
      penable <= 1'b1;
      @(posedge clk);
      apb_idle();
    end
  endtask

  task apb_write_adpcm;
    input [11:2] addr;
    input [31:0] data;
    begin
      @(posedge clk);
      apb_idle();
      adpcm_psel <= 1'b1;
      paddr      <= addr;
      pwrite     <= 1'b1;
      pwdata     <= data;
      @(posedge clk);
      penable <= 1'b1;
      @(posedge clk);
      apb_idle();
    end
  endtask

  task apb_write_dma;
    input [11:2] addr;
    input [31:0] data;
    begin
      @(posedge clk);
      apb_idle();
      dma_psel <= 1'b1;
      paddr    <= addr;
      pwrite   <= 1'b1;
      pwdata   <= data;
      @(posedge clk);
      penable <= 1'b1;
      @(posedge clk);
      apb_idle();
    end
  endtask

  task drive_i2s_left_sample;
    input [23:0] sample;
    integer bit_i;
    begin
      wait (mic_ws == 1'b1);
      wait (mic_ws == 1'b0);
      @(negedge mic_sck);
      for (bit_i = 23; bit_i >= 0; bit_i = bit_i - 1) begin
        mic_sd = sample[bit_i];
        @(negedge mic_sck);
      end
      for (bit_i = 0; bit_i < 8; bit_i = bit_i + 1) begin
        mic_sd = 1'b0;
        @(negedge mic_sck);
      end
    end
  endtask

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      pcm_count <= 0;
      pcm_nonzero <= 0;
    end else if (pcm_valid && pcm_ready) begin
      pcm_count <= pcm_count + 1;
      if (pcm_sample != 16'h0000)
        pcm_nonzero <= pcm_nonzero + 1;
    end
  end

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      expected_count <= 0;
    end else if (capture_valid && capture_ready) begin
      if (expected_count < IMA_BLOCK_ALIGN)
        expected[expected_count] <= capture_data;
      expected_count <= expected_count + 1;
    end
  end

  initial begin
    apb_idle();
    repeat (10) @(posedge clk);
    rst_n = 1'b1;
    repeat (10) @(posedge clk);

    apb_write_dma(10'h000, 32'h0000_0007);
    apb_write_adpcm(10'h000, 32'h0000_0018);
    apb_write_i2s(10'h001, 32'd5);
    apb_write_i2s(10'h000, 32'h0000_0009);
    apb_write_i2s(10'h000, 32'h0000_0001);
    apb_write_adpcm(10'h000, 32'h0000_0001);

    for (i = 0; i < IMA_SAMPLES_BLOCK; i = i + 1)
      drive_i2s_left_sample(24'h0055aa + (i * 24'h000111));
    apb_write_i2s(10'h000, 32'h0000_0000);

    timeout = 0;
    while ((U_DMA.wr_block_count < 16'd1) && (timeout < 2000000)) begin
      timeout = timeout + 1;
      @(posedge clk);
    end
    if (U_DMA.wr_block_count < 16'd1) begin
      $display("I2S_ADPCM_DMA_SDRAM timeout pcm=%0d captured=%0d blocks=%0d bytes=%0d",
               pcm_count, expected_count, U_DMA.wr_block_count, U_DMA.wr_byte_addr);
      $fatal(1);
    end
    repeat (20) @(posedge clk);

    if (pcm_count != IMA_SAMPLES_BLOCK) begin
      $display("PCM count mismatch: got=%0d expected=%0d", pcm_count, IMA_SAMPLES_BLOCK);
      $fatal(1);
    end
    if (pcm_nonzero == 0) begin
      $display("I2S produced only zero PCM samples");
      $fatal(1);
    end
    if (expected_count < IMA_BLOCK_ALIGN) begin
      $display("ADPCM/DMA captured too few bytes: %0d", expected_count);
      $fatal(1);
    end

    mismatches = 0;
    nonzero_count = 0;
    for (i = 0; i < IMA_BLOCK_ALIGN; i = i + 1) begin
      if (U_SDRAM.sim_mem[i] !== expected[i]) begin
        mismatches = mismatches + 1;
        if (mismatches < 8)
          $display("mismatch byte[%0d]: sdram=%02x expected=%02x", i, U_SDRAM.sim_mem[i], expected[i]);
      end
      if (U_SDRAM.sim_mem[i] !== 8'h00)
        nonzero_count = nonzero_count + 1;
    end

    if (mismatches != 0) begin
      $display("I2S_ADPCM_DMA_SDRAM_FAIL mismatches=%0d first_expected=%02x first_sdram=%02x",
               mismatches, expected[0], U_SDRAM.sim_mem[0]);
      $fatal(1);
    end
    if (nonzero_count < 8) begin
      $display("Too few non-zero bytes in SDRAM block: %0d", nonzero_count);
      $fatal(1);
    end
    if (i2s_overflow || adpcm_overflow || dma_overflow) begin
      $display("Unexpected overflow i2s=%0b adpcm=%0b dma=%0b",
               i2s_overflow, adpcm_overflow, dma_overflow);
      $fatal(1);
    end

    $display("I2S_ADPCM_DMA_SDRAM_PASS pcm=%0d nonzero_pcm=%0d bytes=%0d nonzero_bytes=%0d first=%02x",
             pcm_count, pcm_nonzero, U_DMA.wr_byte_addr, nonzero_count, U_SDRAM.sim_mem[0]);
    $finish;
  end

  apb_i2s_mic U_I2S (
    .PCLK(clk),
    .PRESETn(rst_n),
    .PSEL(i2s_psel),
    .PADDR(paddr),
    .PENABLE(penable),
    .PWRITE(pwrite),
    .PWDATA(pwdata),
    .PRDATA(i2s_prdata),
    .PREADY(),
    .PSLVERR(),
    .MIC_SD(mic_sd),
    .MIC_SCK(mic_sck),
    .MIC_WS(mic_ws),
    .IRQ(),
    .FIFO_LEVEL(),
    .OVERFLOW(i2s_overflow),
    .STREAM_READY(pcm_ready),
    .STREAM_VALID(pcm_valid),
    .STREAM_SAMPLE(pcm_sample)
  );

  apb_adpcm_ima #(
    .IMA_BLOCK_ALIGN(IMA_BLOCK_ALIGN),
    .IMA_SAMPLES_BLOCK(IMA_SAMPLES_BLOCK)
  ) U_ADPCM (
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
