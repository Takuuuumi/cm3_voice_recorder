`timescale 1ns/1ps

module test_top;

  localparam POR_TIME      = 200;
  localparam RESET_TIME    = 15_000;
  localparam FINISH_TIME   = 80_000_000;
  localparam PERIOD_50MHZ  = 2;
  localparam TARGET_BLOCKS = 32;

  reg         clk50MHz;
  reg         rst_n;
  reg         i2s_sd;
  reg         spi_miso;
  reg  [23:0] sample_word;
  integer     settle_cycles;
  integer     mem_idx;
  reg         saw_nonzero;
  wire        SWDIO;
  wire        UART0TXD;
  wire        soc_clk;
  wire        i2s_sck;
  wire        i2s_ws;
  wire        spi_sck;
  wire        spi_cs_n;
  wire        spi_mosi;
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
  wire [9:0]  led;
  wire        simulation_end;
  wire        debug_tester_enable;
  wire [7:0]  auxctrl;
  wire        spi0;
  wire        spi1;
  wire        i2c0;
  wire        i2c1;
  wire        uart0;
  wire        uart1;

  initial clk50MHz = 1'b0;
  always #(PERIOD_50MHZ/2) clk50MHz = ~clk50MHz;

  initial begin
    rst_n = 1'b0;
    i2s_sd = 1'b0;
    spi_miso = 1'b0;
    sample_word = 24'h0055aa;
    #(POR_TIME + RESET_TIME);
    rst_n = 1'b1;
  end
  assign soc_clk = clk50MHz;

  initial begin
    $display("Starting minimum_top smoke simulation");
    #FINISH_TIME;
    $display("SOC smoke test timed out after %0t ns", FINISH_TIME);
    $finish;
  end

  initial begin
    wait (rst_n);
    wait (U_MINIMUM_TOP.U_APB_ADPCM_IMA.total_blocks >= 16'd1);
    for (settle_cycles = 0; settle_cycles < 16; settle_cycles = settle_cycles + 1)
      @(posedge soc_clk);
    saw_nonzero = 1'b0;
    for (mem_idx = 0; mem_idx < 16; mem_idx = mem_idx + 1) begin
      if (U_MINIMUM_TOP.U_AHB_SDRAM_SLAVE.sim_mem[mem_idx] !== 8'h00)
        saw_nonzero = 1'b1;
    end
    if ((U_MINIMUM_TOP.U_APB_AUDIO_DMA_MASTER.wr_byte_addr == 0) || !saw_nonzero) begin
      $display("ERROR: DMA did not write non-zero data into SDRAM buffer");
      $display("debug: dma_htrans=%0h dma_haddr=%08x dma_hready=%0b dma_hresp=%0h",
               U_MINIMUM_TOP.dma_htrans, U_MINIMUM_TOP.dma_haddr,
               U_MINIMUM_TOP.dma_hready, U_MINIMUM_TOP.dma_hresp);
      $display("debug: dma_wr_bytes=%0d dma_wr_blocks=%0d stream_valid=%0b stream_ready=%0b stream_last=%0b",
               U_MINIMUM_TOP.U_APB_AUDIO_DMA_MASTER.wr_byte_addr,
               U_MINIMUM_TOP.U_APB_AUDIO_DMA_MASTER.wr_block_count,
               U_MINIMUM_TOP.dma_stream_valid,
               U_MINIMUM_TOP.dma_stream_ready,
               U_MINIMUM_TOP.dma_stream_last);
      $display("debug: dma_enable=%0b dma_state=%0b dma_overflow=%0b",
               U_MINIMUM_TOP.U_APB_AUDIO_DMA_MASTER.enable,
               U_MINIMUM_TOP.U_APB_AUDIO_DMA_MASTER.state,
               U_MINIMUM_TOP.U_APB_AUDIO_DMA_MASTER.overflow);
      $display("debug: mi2 hsel=%0b htrans=%0h hwrite=%0b haddr=%08x hwdata=%08x",
               U_MINIMUM_TOP.hselmi2, U_MINIMUM_TOP.htransmi2,
               U_MINIMUM_TOP.hwritemi2, U_MINIMUM_TOP.haddrmi2,
               U_MINIMUM_TOP.hwdatami2);
      $finish;
    end

    wait (U_MINIMUM_TOP.U_APB_AUDIO_DMA_MASTER.wr_block_count >= TARGET_BLOCKS);
    wait (spi_cs_n == 1'b0);
    #1000;
    $display("Smoke pass: i2s_samples=%0d adpcm_blocks=%0d dma_bytes=%0d spi_busy=%0b",
             U_MINIMUM_TOP.U_APB_I2S_MIC.sample_count,
             U_MINIMUM_TOP.U_APB_ADPCM_IMA.total_blocks,
             U_MINIMUM_TOP.U_APB_AUDIO_DMA_MASTER.wr_byte_addr,
             U_MINIMUM_TOP.U_APB_SPI_FLASH.busy);
    $finish;
  end

  task drive_i2s_left_sample;
    input [23:0] sample;
    integer i;
    begin
      wait (i2s_ws == 1'b1);
      wait (i2s_ws == 1'b0);
      @(negedge i2s_sck);
      for (i = 23; i >= 0; i = i - 1) begin
        i2s_sd = sample[i];
        @(negedge i2s_sck);
      end
      for (i = 0; i < 8; i = i + 1) begin
        i2s_sd = 1'b0;
        @(negedge i2s_sck);
      end
    end
  endtask

  initial begin
    wait (rst_n);
    forever begin
      drive_i2s_left_sample(sample_word);
      sample_word = sample_word + 24'h000111;
    end
  end

  minimum_top U_MINIMUM_TOP (
     .CLK(soc_clk),
     .RESETn(rst_n),
     .SWDCLK(1'b0),
     .SWDIO(SWDIO),
     .UART0RXD_i(1'b1),
     .UART0TXD_o(UART0TXD),
     .KEY0_N_i(1'b1),
     .I2S_SD_i(i2s_sd),
     .I2S_SCK_o(i2s_sck),
     .I2S_WS_o(i2s_ws),
     .SPI_SCK_o(spi_sck),
     .SPI_CS_N_o(spi_cs_n),
     .SPI_MOSI_o(spi_mosi),
     .SPI_MISO_i(spi_miso),
     .DRAM_ADDR_o(dram_addr),
     .DRAM_BA_o(dram_ba),
     .DRAM_CAS_N_o(dram_cas_n),
     .DRAM_CKE_o(dram_cke),
     .DRAM_CLK_o(dram_clk),
     .DRAM_CS_N_o(dram_cs_n),
     .DRAM_DQ_io(dram_dq),
     .DRAM_LDQM_o(dram_ldqm),
     .DRAM_RAS_N_o(dram_ras_n),
     .DRAM_UDQM_o(dram_udqm),
     .DRAM_WE_N_o(dram_we_n),
     .LED_o(led)
  );

  cmsdk_uart_capture_ard u_cmsdk_uart_capture_ard (
     .RESETn(rst_n),
     .CLK(soc_clk),
     .RXD(UART0TXD),
     .SIMULATIONEND(simulation_end),
     .DEBUG_TESTER_ENABLE(debug_tester_enable),
     .AUXCTRL(auxctrl),
     .SPI0(spi0),
     .SPI1(spi1),
     .I2C0(i2c0),
     .I2C1(i2c1),
     .UART0(uart0),
     .UART1(uart1)
  );

endmodule
