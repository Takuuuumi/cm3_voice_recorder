`timescale 1ns/1ps

module test();

//==============================================================================
//  Parameter declarations
//==============================================================================
  localparam POR_TIME       = 200;
  localparam RESET_TIME     = 15_000;
  localparam FINISH_TIME    = 2_000_000;
  localparam PERIOD_50MHZ   = 20;

//==============================================================================
//  REG/WIRE declarations
//==============================================================================
reg                             clk50MHz;
reg                             por_n;
reg                             rst_n;
reg                             i2s_sd;
reg                             spi_miso;
wire                            fclk;
wire                            SWDIO;
wire                            UART0TXD;
wire                            i2s_sck;
wire                            i2s_ws;
wire                            spi_sck;
wire                            spi_cs_n;
wire                            spi_mosi;
wire    [9:0]                   led;

//==============================================================================
//  Virtual simulator structural coding
//==============================================================================

//----------------------------------------------------------
//---- Clock Generator
//----------------------------------------------------------
initial begin
  clk50MHz = 1'b1;
end 
always #(PERIOD_50MHZ/2) clk50MHz  = ~clk50MHz;

//----------------------------------------------------------
//---- POR_n and RST_n Generator
//----------------------------------------------------------
initial begin
  por_n  = 1'b0;
  rst_n  = 1'b0;
  i2s_sd = 1'b0;
  spi_miso = 1'b1;

  #(POR_TIME);
  por_n  = 1'b1;

  #(RESET_TIME);
  rst_n = 1'b1;
end

//----------------------------------------------------------
//---- Dump waveform 
//----------------------------------------------------------
// Verdi waveform dump
`ifdef FSDB
initial begin
  $fsdbDumpvars();     //dump all levels of signals
  $fsdbDumpMDA();      //dump memory arrays
  $fsdbDumpon;         //start dump
  #(FINISH_TIME);
  $finish;           //stop dump
end
`endif

//==============================================================================
//  Structural coding
//==============================================================================
//----------------------------------------------------------
//---- FPGA clock
//----------------------------------------------------------
assign  fclk = clk50MHz;


//----------------------------------------------------------
//---- FPGA reset
//----------------------------------------------------------
//==============================================================================
//-- Module Instance Expression
//==============================================================================
minimum_top U_MINIMUM_TOP (
         .CLK                   (fclk)
        ,.RESETn                (rst_n)

        ,.SWDCLK                (1'b0) //i
        ,.SWDIO                 (SWDIO) //i
        ,.UART0RXD_i            (1'b1) //i
        ,.UART0TXD_o            (UART0TXD) //o
        ,.I2S_SD_i              (i2s_sd)
        ,.I2S_SCK_o             (i2s_sck)
        ,.I2S_WS_o              (i2s_ws)
        ,.SPI_SCK_o             (spi_sck)
        ,.SPI_CS_N_o            (spi_cs_n)
        ,.SPI_MOSI_o            (spi_mosi)
        ,.SPI_MISO_i            (spi_miso)
        ,.LED_o                 (led)
);

//-----------------------------------------
// Retarget (printf) on uart0
//-----------------------------------------
cmsdk_uart_capture_ard u_cmsdk_uart_capture_ard (
         .RESETn                (rst_n          ) // Power on reset
        ,.CLK                   (fclk           ) // Clock (baud rate)
        ,.RXD                   (UART0TXD       ) // Received data
        ,.SIMULATIONEND         (               ) // Simulation end indicator
        ,.DEBUG_TESTER_ENABLE   (               ) // Enable debug tester
        ,.AUXCTRL               (               ) // Auxiliary control
        ,.SPI0                  (SPI0           ) // Shield0 SPI enable
        ,.SPI1                  (SPI1           ) // Shield1 SPI enable
        ,.I2C0                  (I2C0           ) // Shield0 I2C enable
        ,.I2C1                  (I2C1           ) // Shield1 I2C enable
        ,.UART0                 (UART0          ) // Shield0 UART enable
        ,.UART1                 (UART1          ) // Shield1 UART enable
);

endmodule
