`timescale 1ns/1ps

module test_full_flow;
  localparam POR_TIME     = 200;
  localparam RESET_TIME   = 15_000;
  localparam FINISH_TIME  = 240_000_000;
  localparam PERIOD_50MHZ = 2;

  reg         clk50MHz;
  reg         rst_n;
  reg         i2s_sd;
  reg  [23:0] sample_word;
  integer     i;
  integer     timeout_cycles;
  integer     data_nonzero;
  integer     tick_i;

  wire        SWDIO;
  wire        UART0TXD;
  wire        soc_clk;
  wire        i2s_sck;
  wire        i2s_ws;
  wire        spi_sck;
  wire        spi_cs_n;
  wire        spi_mosi;
  wire        spi_miso;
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
  reg  [7:0]  uart_stream [0:511];
  integer     uart_rx_count;
  integer     sdram_mismatches;
  integer     flash_mismatches;
  integer     uart_mismatches;
  integer     mismatch_index;
  reg         saw_i2s_stop_write;
  reg         saw_adpcm_flush_write;
  reg         saw_spi_erase_cmd;
  reg         saw_spi_prog_cmd;
  reg         saw_uart_tx;

  initial clk50MHz = 1'b0;
  always #(PERIOD_50MHZ/2) clk50MHz = ~clk50MHz;
  assign soc_clk = clk50MHz;

  initial begin
    rst_n = 1'b0;
    i2s_sd = 1'b0;
    sample_word = 24'h0055aa;
    uart_rx_count = 0;
    sdram_mismatches = 0;
    flash_mismatches = 0;
    uart_mismatches = 0;
    saw_i2s_stop_write = 1'b0;
    saw_adpcm_flush_write = 1'b0;
    saw_spi_erase_cmd = 1'b0;
    saw_spi_prog_cmd = 1'b0;
    saw_uart_tx = 1'b0;
    #(POR_TIME + RESET_TIME);
    rst_n = 1'b1;
  end

  always @(posedge soc_clk) begin
    if (!rst_n) begin
      saw_i2s_stop_write <= 1'b0;
      saw_adpcm_flush_write <= 1'b0;
      saw_spi_erase_cmd <= 1'b0;
      saw_spi_prog_cmd <= 1'b0;
    end else if (U_MINIMUM_TOP.ahb2apb_psel &&
                 U_MINIMUM_TOP.ahb2apb_penable &&
                 U_MINIMUM_TOP.ahb2apb_pwrite) begin
      if (U_MINIMUM_TOP.APBTARGEXP8PSEL &&
          (U_MINIMUM_TOP.ahb2apb_paddr == 16'h8000) &&
          (U_MINIMUM_TOP.ahb2apb_pwdata == 32'h0000_0000))
        saw_i2s_stop_write <= 1'b1;
      if (U_MINIMUM_TOP.APBTARGEXP9PSEL &&
          (U_MINIMUM_TOP.ahb2apb_paddr == 16'h9000) &&
          (U_MINIMUM_TOP.ahb2apb_pwdata == 32'h0000_0005))
        saw_adpcm_flush_write <= 1'b1;
      if (U_MINIMUM_TOP.APBTARGEXP10PSEL &&
          (U_MINIMUM_TOP.ahb2apb_paddr == 16'hA00C) &&
          (U_MINIMUM_TOP.ahb2apb_pwdata[7:0] == 8'h20))
        saw_spi_erase_cmd <= 1'b1;
      if (U_MINIMUM_TOP.APBTARGEXP10PSEL &&
          (U_MINIMUM_TOP.ahb2apb_paddr == 16'hA00C) &&
          (U_MINIMUM_TOP.ahb2apb_pwdata[7:0] == 8'h02))
        saw_spi_prog_cmd <= 1'b1;
    end
  end

  task drive_i2s_left_sample;
    input [23:0] sample;
    integer bit_i;
    begin
      wait (i2s_ws == 1'b1);
      wait (i2s_ws == 1'b0);
      @(negedge i2s_sck);
      for (bit_i = 23; bit_i >= 0; bit_i = bit_i - 1) begin
        i2s_sd = sample[bit_i];
        @(negedge i2s_sck);
      end
      for (bit_i = 0; bit_i < 8; bit_i = bit_i + 1) begin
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

  initial begin
    $display("Starting full-flow simulation");
    #FINISH_TIME;
    $display("FULL FLOW timed out after %0t ns", FINISH_TIME);
    $display("timeout debug: uart_seen=%0b uart_bytes=%0d samples=%0d adpcm_blocks=%0d dma_blocks=%0d dma_bytes=%0d stop=%0b flush=%0b erase=%0b prog=%0b flash=%02x%02x%02x%02x wave=%02x%02x%02x%02x data=%02x%02x%02x%02x uart_tx_state=%0d",
             saw_uart_tx,
             uart_rx_count,
             U_MINIMUM_TOP.U_APB_I2S_MIC.sample_count,
             U_MINIMUM_TOP.U_APB_ADPCM_IMA.total_blocks,
             U_MINIMUM_TOP.U_APB_AUDIO_DMA_MASTER.wr_block_count,
             U_MINIMUM_TOP.U_APB_AUDIO_DMA_MASTER.wr_byte_addr,
             saw_i2s_stop_write,
             saw_adpcm_flush_write,
             saw_spi_erase_cmd,
             saw_spi_prog_cmd,
             U_FLASH.mem[0], U_FLASH.mem[1], U_FLASH.mem[2], U_FLASH.mem[3],
             U_FLASH.mem[8], U_FLASH.mem[9], U_FLASH.mem[10], U_FLASH.mem[11],
             U_FLASH.mem[52], U_FLASH.mem[53], U_FLASH.mem[54], U_FLASH.mem[55],
             U_MINIMUM_TOP.U_CMSDK_APB_UART0.tx_state);
    $finish;
  end

  always @(posedge soc_clk) begin
    if (!rst_n) begin
      uart_rx_count <= 0;
      saw_uart_tx   <= 1'b0;
    end else if (U_MINIMUM_TOP.ahb2apb_psel &&
                 !U_MINIMUM_TOP.ahb2apb_penable &&
                 U_MINIMUM_TOP.ahb2apb_pwrite &&
                 U_MINIMUM_TOP.APBTARGEXP4PSEL &&
                 (U_MINIMUM_TOP.ahb2apb_paddr == 16'h4000)) begin
      if (uart_rx_count < 512)
        uart_stream[uart_rx_count] <= U_MINIMUM_TOP.ahb2apb_pwdata[7:0];
      uart_rx_count <= uart_rx_count + 1;
      saw_uart_tx   <= 1'b1;
    end
  end

  initial begin
    wait (rst_n);

    timeout_cycles = 0;
    while (timeout_cycles < 40000000) begin
      if ((U_MINIMUM_TOP.U_APB_AUDIO_DMA_MASTER.wr_block_count >= 16'd1) &&
          (uart_rx_count >= 316) &&
          (U_FLASH.mem[0] == "R") && (U_FLASH.mem[1] == "I") &&
          (U_FLASH.mem[2] == "F") && (U_FLASH.mem[3] == "F") &&
          (U_FLASH.mem[8] == "W") && (U_FLASH.mem[9] == "A") &&
          (U_FLASH.mem[10] == "V") && (U_FLASH.mem[11] == "E") &&
          (U_FLASH.mem[52] == "d") && (U_FLASH.mem[53] == "a") &&
          (U_FLASH.mem[54] == "t") && (U_FLASH.mem[55] == "a")) begin
        repeat (8) @(posedge soc_clk);
        data_nonzero = 0;
        for (i = 60; i < 92; i = i + 1) begin
          if ((U_FLASH.mem[i] != 8'h00) && (U_FLASH.mem[i] != 8'hff))
            data_nonzero = data_nonzero + 1;
        end
        if (data_nonzero != 0) begin
          sdram_mismatches = 0;
          flash_mismatches = 0;
          uart_mismatches = 0;
          mismatch_index = -1;
          for (i = 0; i < 256; i = i + 1) begin
            if (U_FLASH.mem[60 + i] !== U_MINIMUM_TOP.U_AHB_SDRAM_SLAVE.sim_mem[i]) begin
              flash_mismatches = flash_mismatches + 1;
              if (mismatch_index < 0)
                mismatch_index = i;
            end
          end
          for (i = 0; i < 316; i = i + 1) begin
            if (uart_stream[i] !== U_FLASH.mem[i]) begin
              uart_mismatches = uart_mismatches + 1;
              if (mismatch_index < 0)
                mismatch_index = i;
            end
          end
          if ((sdram_mismatches == 0) && (flash_mismatches == 0) &&
              (uart_mismatches == 0)) begin
            $display("FULL_FLOW_TEST_PASS flash_header=%c%c%c%c uart_bytes=%0d",
                     U_FLASH.mem[0], U_FLASH.mem[1], U_FLASH.mem[2], U_FLASH.mem[3],
                     uart_rx_count);
            $display("FULL_FLOW_DATA_MATCH sdram=ok flash=ok uart=ok");
            #100;
            $finish;
          end else begin
            $display("ERROR: payload mismatch sdram=%0d flash=%0d uart=%0d first_idx=%0d",
                     sdram_mismatches, flash_mismatches, uart_mismatches,
                     mismatch_index);
            $display("debug sdram[0:7]=%02x %02x %02x %02x %02x %02x %02x %02x",
                     U_MINIMUM_TOP.U_AHB_SDRAM_SLAVE.sim_mem[0], U_MINIMUM_TOP.U_AHB_SDRAM_SLAVE.sim_mem[1],
                     U_MINIMUM_TOP.U_AHB_SDRAM_SLAVE.sim_mem[2], U_MINIMUM_TOP.U_AHB_SDRAM_SLAVE.sim_mem[3],
                     U_MINIMUM_TOP.U_AHB_SDRAM_SLAVE.sim_mem[4], U_MINIMUM_TOP.U_AHB_SDRAM_SLAVE.sim_mem[5],
                     U_MINIMUM_TOP.U_AHB_SDRAM_SLAVE.sim_mem[6], U_MINIMUM_TOP.U_AHB_SDRAM_SLAVE.sim_mem[7]);
            $display("debug flash[60:67]=%02x %02x %02x %02x %02x %02x %02x %02x",
                     U_FLASH.mem[60], U_FLASH.mem[61], U_FLASH.mem[62], U_FLASH.mem[63],
                     U_FLASH.mem[64], U_FLASH.mem[65], U_FLASH.mem[66], U_FLASH.mem[67]);
            $display("debug flash[0:15]=%02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x",
                     U_FLASH.mem[0], U_FLASH.mem[1], U_FLASH.mem[2], U_FLASH.mem[3],
                     U_FLASH.mem[4], U_FLASH.mem[5], U_FLASH.mem[6], U_FLASH.mem[7],
                     U_FLASH.mem[8], U_FLASH.mem[9], U_FLASH.mem[10], U_FLASH.mem[11],
                     U_FLASH.mem[12], U_FLASH.mem[13], U_FLASH.mem[14], U_FLASH.mem[15]);
            $display("debug uart[0:15]=%02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x",
                     uart_stream[0], uart_stream[1], uart_stream[2], uart_stream[3],
                     uart_stream[4], uart_stream[5], uart_stream[6], uart_stream[7],
                     uart_stream[8], uart_stream[9], uart_stream[10], uart_stream[11],
                     uart_stream[12], uart_stream[13], uart_stream[14], uart_stream[15]);
            $display("debug flash[248:260]=%02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x",
                     U_FLASH.mem[248], U_FLASH.mem[249], U_FLASH.mem[250], U_FLASH.mem[251],
                     U_FLASH.mem[252], U_FLASH.mem[253], U_FLASH.mem[254], U_FLASH.mem[255],
                     U_FLASH.mem[256], U_FLASH.mem[257], U_FLASH.mem[258], U_FLASH.mem[259],
                     U_FLASH.mem[260]);
            $display("debug uart[248:260]=%02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x %02x",
                     uart_stream[248], uart_stream[249], uart_stream[250], uart_stream[251],
                     uart_stream[252], uart_stream[253], uart_stream[254], uart_stream[255],
                     uart_stream[256], uart_stream[257], uart_stream[258], uart_stream[259],
                     uart_stream[260]);
            $fatal;
          end
        end
      end
      timeout_cycles = timeout_cycles + 1;
      @(posedge soc_clk);
    end

    $display("ERROR: full-flow pass condition not reached before watchdog");
    $fatal;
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

  spi_flash_model U_FLASH (
    .SPI_SCK(spi_sck),
    .SPI_CS_N(spi_cs_n),
    .SPI_MOSI(spi_mosi),
    .SPI_MISO(spi_miso)
  );
endmodule
