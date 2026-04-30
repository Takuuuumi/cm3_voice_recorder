`timescale 1ns/1ps

module tb_minimum_top_button_path;
  reg         clk;
  reg         resetn;
  reg         key0_n;
  reg         i2s_sd;
  reg         spi_miso;
  wire        swdio;
  wire        uart_txd;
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

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
  end

  minimum_top U_MINIMUM_TOP (
    .CLK(clk),
    .RESETn(resetn),
    .SWDCLK(1'b0),
    .SWDIO(swdio),
    .UART0RXD_i(1'b1),
    .UART0TXD_o(uart_txd),
    .KEY0_N_i(key0_n),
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

  initial begin
    resetn = 1'b0;
    key0_n = 1'b1;
    i2s_sd = 1'b0;
    spi_miso = 1'b0;

    repeat (10) @(posedge clk);
    resetn = 1'b1;
    repeat (10) @(posedge clk);

    if (U_MINIMUM_TOP.U_APB_BUTTON_CTRL.stop_latched !== 1'b0) begin
      $display("ERROR: stop latch set after reset");
      $fatal;
    end

    key0_n = 1'b0;
    repeat (6) @(posedge clk);
    if (U_MINIMUM_TOP.U_APB_BUTTON_CTRL.stop_latched !== 1'b1) begin
      $display("ERROR: KEY0 top-level path did not set stop latch");
      $fatal;
    end

    key0_n = 1'b1;
    repeat (6) @(posedge clk);
    if (U_MINIMUM_TOP.U_APB_BUTTON_CTRL.stop_latched !== 1'b1) begin
      $display("ERROR: stop latch did not hold after KEY0 release");
      $fatal;
    end

    $display("** TB_MINIMUM_TOP_BUTTON_PATH PASSED **");
    $finish;
  end
endmodule
