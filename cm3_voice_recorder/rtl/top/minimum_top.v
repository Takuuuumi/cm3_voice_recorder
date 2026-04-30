`timescale 1ns/1ns

module minimum_top(
// --------------------------------------------------------------------------
// Port Definitions
// --------------------------------------------------------------------------
         input  wire          CLK                   // Oscillator
        ,input  wire          RESETn
         // Debug
        ,input  wire          SWDCLK                // SWD Clk / JTAG TCK
        ,inout  wire          SWDIO                 // SWD I/O / JTAG TMS
        ,input  wire          UART0RXD_i            // Serial input
        ,output wire          UART0TXD_o            // Transmit data output
        ,input  wire          KEY0_N_i
        ,input  wire          I2S_SD_i
        ,output wire          I2S_SCK_o
        ,output wire          I2S_WS_o
        ,output wire          SPI_SCK_o
        ,output wire          SPI_CS_N_o
        ,output wire          SPI_MOSI_o
        ,input  wire          SPI_MISO_i
        ,output wire [12:0]   DRAM_ADDR_o
        ,output wire [1:0]    DRAM_BA_o
        ,output wire          DRAM_CAS_N_o
        ,output wire          DRAM_CKE_o
        ,output wire          DRAM_CLK_o
        ,output wire          DRAM_CS_N_o
        ,inout  wire [15:0]   DRAM_DQ_io
        ,output wire          DRAM_LDQM_o
        ,output wire          DRAM_RAS_N_o
        ,output wire          DRAM_UDQM_o
        ,output wire          DRAM_WE_N_o
        ,output wire [9:0]    LED_o

);
  parameter                     AW = 16; 
   
  // --------------------------------------------------------------------------
  // Internal wires
  // --------------------------------------------------------------------------
  // ------------------------------------------------------------
  // CORTEXM3INTEGRATIONDS
  // ------------------------------------------------------------
  // Connect Code Bus to ROM
   // CPU I-Code bus
   wire   [31:0] haddri;
   wire    [1:0] htransi;
   wire    [2:0] hsizei;
   wire    [2:0] hbursti;
   wire    [3:0] hproti;
   wire    [1:0] memattri;
   wire   [31:0] hrdatai;
   wire          hreadyi;

   // CPU D-Code bus
   wire   [31:0] haddrd;
   wire    [1:0] htransd;
   wire    [1:0] hmasterd;
   wire    [2:0] hsized;
   wire    [2:0] hburstd;
   wire    [3:0] hprotd;
   wire    [1:0] memattrd;
   wire   [31:0] hwdatad;
   wire          hwrited;
   wire          exreqd;
   wire   [31:0] hrdatad;
   wire          hreadyd;
 
   wire          exrespd = 1'b0;

  // CPU System bus
   wire   [31:0] haddrs; 
   wire    [2:0] hbursts; 
   wire          hmastlocks; 
   wire    [3:0] hprots; 
   wire    [2:0] hsizes; 
   wire    [1:0] htranss; 
   wire   [31:0] hwdatas; 
   wire          hwrites; 
   wire   [31:0] hrdatas; 
   wire          hreadys; 

  // ------------------------------------------------------------
  // BusMatrix
  // ------------------------------------------------------------
    // output port mi0
    wire         hselmi0;          // slave select
    wire  [31:0] haddrmi0;         // address bus
    wire   [1:0] htransmi0;        // transfer type
    wire         hwritemi0;        // transfer direction
    wire   [2:0] hsizemi0;         // transfer size
    wire   [2:0] hburstmi0;        // burst type
    wire   [3:0] hprotmi0;         // protection control
    wire   [3:0] hmastermi0;       // master select
    wire  [31:0] hwdatami0;        // write data
    wire         hmastlockmi0;     // locked sequence
    wire         hreadymuxmi0;     // transfer done

    wire  [31:0] hrdatami0;        // read data bus
    wire         hreadyoutmi0;     // hready feedback
    wire   [1:0] hrespmi0;         // transfer response
    wire  [31:0] hausermi0;        // address user signals
    wire  [31:0] hwusermi0;        // write-data usER signals
    wire  [31:0] hrusermi0;        // read-data useR signals

    // output port mi1
    wire         hselmi1;          // slave select
    wire  [31:0] haddrmi1;         // address bus
    wire   [1:0] htransmi1;        // transfer type
    wire         hwritemi1;        // transfer direction
    wire   [2:0] hsizemi1;         // transfer size
    wire   [2:0] hburstmi1;        // burst type
    wire   [3:0] hprotmi1;         // protection control
    wire   [3:0] hmastermi1;       // master select
    wire  [31:0] hwdatami1;        // write data
    wire         hmastlockmi1;     // locked sequence
    wire         hreadymuxmi1;     // transfer done

    wire  [31:0] hrdatami1;        // read data bus
    wire         hreadyoutmi1;     // hready feedback
    wire   [1:0] hrespmi1;         // transfer response
    wire  [31:0] hausermi1;        // address user signals
    wire  [31:0] hwusermi1;        // write-data usER signals
    wire  [31:0] hrusermi1;        // read-data useR signals

    // output port mi2
    wire         hselmi2;          // slave select
    wire  [31:0] haddrmi2;         // address bus
    wire   [1:0] htransmi2;        // transfer type
    wire         hwritemi2;        // transfer direction
    wire   [2:0] hsizemi2;         // transfer size
    wire   [2:0] hburstmi2;        // burst type
    wire   [3:0] hprotmi2;         // protection control
    wire   [3:0] hmastermi2;       // master select
    wire  [31:0] hwdatami2;        // write data
    wire         hmastlockmi2;     // locked sequence
    wire         hreadymuxmi2;     // transfer done

    wire  [31:0] hrdatami2;        // read data bus
    wire         hreadyoutmi2;     // hready feedback
    wire   [1:0] hrespmi2;         // transfer response
    wire  [31:0] hausermi2;        // address user signals
    wire  [31:0] hwusermi2;        // write-data usER signal
    wire  [31:0] hrusermi2;        // read-data useR signals

  // ------------------------------------------------------------
  // AHB2SRAM 
  // ------------------------------------------------------------
    wire                              hresp;
    //SRAM instantiation
    wire [31:0]                       SRAMRDATA;             // SRAM Read data bus
    wire [AW -3: 0]                   SRAMADDR;              // SRAM address
    wire [3:0]                        SRAMWREN;              // SRAM Byte write enable
    wire [31:0]                       SRAMWDATA;             // SRAM Write data
    wire                              SRAMCS;                // SRAM Chip select

  // AHB2APB wires
  wire   [15:0] ahb2apb_paddr;     // APB Address
  wire          ahb2apb_penable;   // APB Enable
  wire          ahb2apb_pwrite;    // APB Write
  wire    [3:0] ahb2apb_pstrb;     // APB Byte Strobe
  wire    [2:0] ahb2apb_pprot;     // APB Prot
  wire   [31:0] ahb2apb_pwdata;    // APB write data
  wire          ahb2apb_psel;      // APB Select
  wire   [31:0] ahb2apb_prdata;    // Read data for each APB slave
  wire          ahb2apb_pready;    // Ready for each APB slave
  wire          ahb2apb_pslverr;   // Error state for each APB slave

  // APBTARGEXP0
  wire   [11:0] APBTARGEXP0PADDR;   // APB Address
  wire          APBTARGEXP0PENABLE; // APB Enable
  wire          APBTARGEXP0PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP0PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP0PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP0PWDATA;  // APB write data
  wire          APBTARGEXP0PSEL;    // APB Select
  wire   [31:0] APBTARGEXP0PRDATA;  // APB Read data
  wire          APBTARGEXP0PREADY;  // APB ready
  wire          APBTARGEXP0PSLVERR; // APB Slave Error

  // APBTARGEXP1
  wire   [11:0] APBTARGEXP1PADDR;   // APB Address
  wire          APBTARGEXP1PENABLE; // APB Enable
  wire          APBTARGEXP1PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP1PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP1PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP1PWDATA;  // APB write data
  wire          APBTARGEXP1PSEL;    // APB Select
  wire   [31:0] APBTARGEXP1PRDATA;  // APB Read data
  wire          APBTARGEXP1PREADY;  // APB ready
  wire          APBTARGEXP1PSLVERR; // APB Slave Error

  // APBTARGEXP2
  wire   [11:0] APBTARGEXP2PADDR;   // APB Address
  wire          APBTARGEXP2PENABLE; // APB Enable
  wire          APBTARGEXP2PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP2PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP2PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP2PWDATA;  // APB write data
  wire          APBTARGEXP2PSEL;    // APB Select
  wire   [31:0] APBTARGEXP2PRDATA;  // APB Read data
  wire          APBTARGEXP2PREADY;  // APB ready
  wire          APBTARGEXP2PSLVERR; // APB Slave Error

  // APBTARGEXP3
  wire   [11:0] APBTARGEXP3PADDR;   // APB Address
  wire          APBTARGEXP3PENABLE; // APB Enable
  wire          APBTARGEXP3PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP3PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP3PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP3PWDATA;  // APB write data
  wire          APBTARGEXP3PSEL;    // APB Select
  wire   [31:0] APBTARGEXP3PRDATA;  // APB Read data
  wire          APBTARGEXP3PREADY;  // APB ready
  wire          APBTARGEXP3PSLVERR; // APB Slave Error

  // APBTARGEXP4
  wire   [11:0] APBTARGEXP4PADDR;   // APB Address
  wire          APBTARGEXP4PENABLE; // APB Enable
  wire          APBTARGEXP4PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP4PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP4PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP4PWDATA;  // APB write data
  wire          APBTARGEXP4PSEL;    // APB Select
  wire   [31:0] APBTARGEXP4PRDATA;  // APB Read data
  wire          APBTARGEXP4PREADY;  // APB ready
  wire          APBTARGEXP4PSLVERR; // APB Slave Error

  // APBTARGEXP5
  wire   [11:0] APBTARGEXP5PADDR;   // APB Address
  wire          APBTARGEXP5PENABLE; // APB Enable
  wire          APBTARGEXP5PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP5PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP5PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP5PWDATA;  // APB write data
  wire          APBTARGEXP5PSEL;    // APB Select
  wire   [31:0] APBTARGEXP5PRDATA;  // APB Read data
  wire          APBTARGEXP5PREADY;  // APB ready
  wire          APBTARGEXP5PSLVERR; // APB Slave Error

  // APBTARGEXP6
  wire   [11:0] APBTARGEXP6PADDR;   // APB Address
  wire          APBTARGEXP6PENABLE; // APB Enable
  wire          APBTARGEXP6PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP6PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP6PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP6PWDATA;  // APB write data
  wire          APBTARGEXP6PSEL;    // APB Select
  wire   [31:0] APBTARGEXP6PRDATA;  // APB Read data
  wire          APBTARGEXP6PREADY;  // APB ready
  wire          APBTARGEXP6PSLVERR; // APB Slave Error

  // APBTARGEXP7
  wire   [11:0] APBTARGEXP7PADDR;   // APB Address
  wire          APBTARGEXP7PENABLE; // APB Enable
  wire          APBTARGEXP7PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP7PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP7PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP7PWDATA;  // APB write data
  wire          APBTARGEXP7PSEL;    // APB Select
  wire   [31:0] APBTARGEXP7PRDATA;  // APB Read data
  wire          APBTARGEXP7PREADY;  // APB ready
  wire          APBTARGEXP7PSLVERR; // APB Slave Error

  // APBTARGEXP8
  wire   [11:0] APBTARGEXP8PADDR;   // APB Address
  wire          APBTARGEXP8PENABLE; // APB Enable
  wire          APBTARGEXP8PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP8PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP8PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP8PWDATA;  // APB write data
  wire          APBTARGEXP8PSEL;    // APB Select
  wire   [31:0] APBTARGEXP8PRDATA;  // APB Read data
  wire          APBTARGEXP8PREADY;  // APB ready
  wire          APBTARGEXP8PSLVERR; // APB Slave Error

  // APBTARGEXP9
  wire   [11:0] APBTARGEXP9PADDR;   // APB Address
  wire          APBTARGEXP9PENABLE; // APB Enable
  wire          APBTARGEXP9PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP9PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP9PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP9PWDATA;  // APB write data
  wire          APBTARGEXP9PSEL;    // APB Select
  wire   [31:0] APBTARGEXP9PRDATA;  // APB Read data
  wire          APBTARGEXP9PREADY;  // APB ready
  wire          APBTARGEXP9PSLVERR; // APB Slave Error

  // APBTARGEXP10
  wire   [11:0] APBTARGEXP10PADDR;   // APB Address
  wire          APBTARGEXP10PENABLE; // APB Enable
  wire          APBTARGEXP10PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP10PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP10PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP10PWDATA;  // APB write data
  wire          APBTARGEXP10PSEL;    // APB Select
  wire   [31:0] APBTARGEXP10PRDATA;  // APB Read data
  wire          APBTARGEXP10PREADY;  // APB ready
  wire          APBTARGEXP10PSLVERR; // APB Slave Error

  // APBTARGEXP11
  wire   [11:0] APBTARGEXP11PADDR;   // APB Address
  wire          APBTARGEXP11PENABLE; // APB Enable
  wire          APBTARGEXP11PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP11PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP11PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP11PWDATA;  // APB write data
  wire          APBTARGEXP11PSEL;    // APB Select
  wire   [31:0] APBTARGEXP11PRDATA;  // APB Read data
  wire          APBTARGEXP11PREADY;  // APB ready
  wire          APBTARGEXP11PSLVERR; // APB Slave Error

  // APBTARGEXP12
  wire   [11:0] APBTARGEXP12PADDR;   // APB Address
  wire          APBTARGEXP12PENABLE; // APB Enable
  wire          APBTARGEXP12PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP12PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP12PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP12PWDATA;  // APB write data
  wire          APBTARGEXP12PSEL;    // APB Select
  wire   [31:0] APBTARGEXP12PRDATA;  // APB Read data
  wire          APBTARGEXP12PREADY;  // APB ready
  wire          APBTARGEXP12PSLVERR; // APB Slave Error

  // APBTARGEXP13
  wire   [11:0] APBTARGEXP13PADDR;   // APB Address
  wire          APBTARGEXP13PENABLE; // APB Enable
  wire          APBTARGEXP13PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP13PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP13PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP13PWDATA;  // APB write data
  wire          APBTARGEXP13PSEL;    // APB Select
  wire   [31:0] APBTARGEXP13PRDATA;  // APB Read data
  wire          APBTARGEXP13PREADY;  // APB ready
  wire          APBTARGEXP13PSLVERR; // APB Slave Error

  // APBTARGEXP14
  wire   [11:0] APBTARGEXP14PADDR;   // APB Address
  wire          APBTARGEXP14PENABLE; // APB Enable
  wire          APBTARGEXP14PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP14PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP14PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP14PWDATA;  // APB write data
  wire          APBTARGEXP14PSEL;    // APB Select
  wire   [31:0] APBTARGEXP14PRDATA;  // APB Read data
  wire          APBTARGEXP14PREADY;  // APB ready
  wire          APBTARGEXP14PSLVERR; // APB Slave Error

  // APBTARGEXP15
  wire   [11:0] APBTARGEXP15PADDR;   // APB Address
  wire          APBTARGEXP15PENABLE; // APB Enable
  wire          APBTARGEXP15PWRITE;  // APB Write
  wire    [3:0] APBTARGEXP15PSTRB;   // APB Byte Strobe
  wire    [2:0] APBTARGEXP15PPROT;   // APB Prot
  wire   [31:0] APBTARGEXP15PWDATA;  // APB write data
  wire          APBTARGEXP15PSEL;    // APB Select
  wire   [31:0] APBTARGEXP15PRDATA;  // APB Read data
  wire          APBTARGEXP15PREADY;  // APB ready
  wire          APBTARGEXP15PSLVERR; // APB Slave Error

 wire         GPIO0_HRESP;
 wire         apb_hresp;

 wire         UART0TXINT_o;         // Transmit Interrupt
 wire         UART0RXINT_o;         // Receive Interrupt
 wire         UART0TXOVRINT_o;      // Transmit overrun Interrupt
 wire         UART0RXOVRINT_o;      // Receive overrun Interrupt
 wire         UART0UARTINT_o;       // Combined interrupt
 wire         I2SINT_o;
 wire         SPIINT_o;
 wire         i2s_overflow;
 wire  [4:0]  i2s_fifo_level;
  wire         adpcm_valid;
 wire         adpcm_stream_ready;
 wire         adpcm_stream_valid;
 wire  [15:0] adpcm_stream_sample;
 wire  [3:0]  adpcm_fifo_blocks;
 wire         adpcm_overflow;
 wire         dma_stream_valid;
 wire  [7:0]  dma_stream_data;
 wire         dma_stream_last;
 wire         dma_stream_ready;
 wire         dma_overflow;
 wire  [31:0] dma_haddr;
 wire   [1:0] dma_htrans;
 wire         dma_hwrite;
 wire   [2:0] dma_hsize;
 wire   [2:0] dma_hburst;
 wire   [3:0] dma_hprot;
 wire   [3:0] dma_hmaster;
 wire  [31:0] dma_hwdata;
 wire         dma_hmastlock;
 wire  [31:0] dma_hauser;
 wire  [31:0] dma_hwuser;
 wire  [31:0] dma_hrdata;
 wire         dma_hready;
 wire   [1:0] dma_hresp;
 wire  [31:0] dma_hruser;
 wire         spi_busy;
 wire         SYSRESETn;
 wire         dbg_tdo;
 wire         dbg_tdo_nen;
 wire         dbg_jtag_nsw;
 wire         dbg_swo;
 wire         lockup;
 wire         hreadymi0;
 wire         hreadymi1;
 wire         hreadymi2;
 wire         APBQACTIVE;
 wire         UART0TXEN_o;
 wire         UART0BAUDTICK_o;

  // ------------------------------------------------------------
  // CortexM3 Integration level configurations
  // ------------------------------------------------------------
   // Debug signals (TDO pin is used for SWV unless JTAG mode is active)
   wire          dbg_swdo;                   // SWD I/O 3-state output
   wire          dbg_swdo_en;                // SWD I/O 3-state enable
   assign        SWDIO          = dbg_swdo_en          ? dbg_swdo   : 1'bz;

   // CoreSight requires a loopback from REQ to ACK for a minimal
   // debug power control implementation
   wire          cpu0cdbgpwrupreq;          // Debug Power Domain up request
   wire          cpu0cdbgpwrupack;          // Debug Power Domain up acknowledge
   assign        cpu0cdbgpwrupack = cpu0cdbgpwrupreq;

   reg  [6 -1: 0]   resetn_sync;
   wire             sysresetreq;
   always @ (posedge CLK or negedge RESETn)
   begin
     if(!RESETn) begin
       resetn_sync <= 0;
     end else if (sysresetreq) begin
       resetn_sync <= 0;
     end else begin
       resetn_sync <= {resetn_sync[6 -2: 0], 1'b1};
     end
   end
   assign SYSRESETn = resetn_sync[6 -1];

   // Interrupt singles
   wire [31:0]   apb_int;
   wire [239:0]  irq = {{208{1'b0}}, apb_int};

   // DesignStart simplified integration level
   CORTEXM3INTEGRATIONDS u_CORTEXM3INTEGRATION (
      // Inputs
      .ISOLATEn       (1'b1),               // Active low to isolate core power domain
      .RETAINn        (1'b1),               // Active low to retain core state during power-down

      // Resets
      .PORESETn       (RESETn),             // Power on reset - reset processor and debugSynchronous to FCLK and HCLK
      .SYSRESETn      (SYSRESETn),          // System reset   - reset processor onlySynchronous to FCLK and HCLK
      .RSTBYPASS      (1'b0),               // Reset bypass - active high to disable internal generated reset for testing (e.gATPG)
      .CGBYPASS       (1'b0),               // Clock gating bypass - active high to disable internal clock gating for testing
      .SE             (1'b0),               // DFT is tied off in this example

      // Clocks
      .FCLK           (CLK),                // Free running clock - NVIC, SysTick, debug
      .HCLK           (CLK),                // System clock - AHB, processor
                                            // it is separated so that it can be gated off when no debugger is attached
      .TRACECLKIN     (1'B0),               // Trace clock input.  REVISIT, does it want its own named signal as an input?
      // SysTick
      .STCLK          (CLK),                // External reference clock for SysTick (Not really a clock, it is sampled by DFF)
                                            // Must be synchronous to FCLK or tied when no alternative clock source
      .STCALIB        ({1'b1,               // No alternative clock source
                        1'b0,               // Exact multiple of 10ms from FCLK
                        24'h1E848}),        // Calibration value for SysTick for 12.5 MHz source

      .AUXFAULT       ({32{1'b0}}),         // Auxiliary Fault Status Register inputs: Connect to fault status generating logic
                                            // if required. Result appears in the Auxiliary Fault Status Register at address
                                            // 0xE000ED3C. A one-cycle pulse of information results in the information being stored
                                            // in the corresponding bit until a write-clear occurs.

      // Configuration - system
      .BIGEND         (1'b0),               // Select when exiting system reset - Peripherals in this system do not support BIGEND
      .DNOTITRANS     (1'b1),               // I-CODE & D-CODE merging configuration.
                                            // This disable I-CODE from generating a transfer when D-CODE bus need a transfer
                                            // Must be HIGH when using the Designstart system

      // SWJDAP signal for single processor mode
      .nTRST          (1'b1),               // JTAG TAP Reset
      .SWCLKTCK       (SWDCLK),             // SW/JTAG Clock
      .SWDITMS        (SWDIO),              // SW Debug Data In / JTAG Test Mode Select
      .TDI            (1'b0),               // JTAG TAP Data In / Alternative input function
      .CDBGPWRUPACK   (cpu0cdbgpwrupack),   // Debug Power Domain up acknowledge.

      // IRQs
      .INTISR         (irq[239:0]),         // Interrupts
      .INTNMI         (1'b0),               // Non-maskable Interrupt

      // I-CODE Bus
      .HREADYI        (hreadyi),            // I-CODE bus ready
      .HRDATAI        (hrdatai),            // I-CODE bus read data
      .HRESPI         (2'b00),              // I-CODE bus response
      .IFLUSH         (1'b0),               // Prefetch flush - fixed when using the Designstart system

      // D-CODE Bus
      .HREADYD        (hreadyd),            // D-CODE bus ready
      .HRDATAD        (hrdatad),            // D-CODE bus read data
      .HRESPD         (2'b00),              // D-CODE bus response
      .EXRESPD        (exrespd),            // D-CODE bus exclusive response

      // System Bus
      .HREADYS        (hreadys),            // System bus ready
      .HRDATAS        (hrdatas),            // System bus read data
      .HRESPS         (2'b00),              // System bus response
      .EXRESPS        (1'b0),               // System bus exclusive response

      // Sleep
      .RXEV           (1'b0),               // Receive Event input
      .SLEEPHOLDREQn  (1'b1),               // Extend Sleep request

      // External Debug Request
      .EDBGRQ         (1'b0),               // External Debug request to CPU
      .DBGRESTART     (1'b0),               // Debug Restart request - Not needed in a single CPU system

      // DAP HMASTER override
      .FIXMASTERTYPE  (1'b0),               // Tie High to override HMASTER for AHB-AP accesses

      // WIC
      .WICENREQ       (1'b0),               // Active HIGH request for deep sleep to be WIC-based deep sleep
                                            // This should be driven from a PMU

      // Timestamp interface
      .TSVALUEB       ({48{1'b0}}),         // Binary coded timestamp value for trace - Trace is not used in this course
      // Timestamp clock ratio change is rarely used

      // Configuration - debug
      .DBGEN          (1'b1),               // Halting Debug Enable
      .NIDEN          (1'b1),               // Non-invasive debug enable for ETM
      .MPUDISABLE     (1'b0),               // Tie high to emulate processor with no MPU

      // SWJDAP signal for single processor mode
      .TDO            (dbg_tdo),            // JTAG TAP Data Out // REVISIT needs mux for SWV
      .nTDOEN         (dbg_tdo_nen),        // TDO enable
      .CDBGPWRUPREQ   (cpu0cdbgpwrupreq),   // Debug Power Domain up request
      .SWDO           (dbg_swdo),           // SW Data Out
      .SWDOEN         (dbg_swdo_en),        // SW Data Out Enable
      .JTAGNSW        (dbg_jtag_nsw),       // JTAG/not Serial Wire Mode

      // Single Wire Viewer
      .SWV            (dbg_swo),            // SingleWire Viewer Data

      // TPIU signals for single processor mode
      .TRACECLK       (/*left_blank*/),     // TRACECLK output
      .TRACEDATA      (/*left_blank*/),     // Trace Data

      // CoreSight AHB Trace Macrocell (HTM) bus capture interface
      // Connected here for visibility but usually not used in SoC.
      .HTMDHADDR      (/*left_blank*/),     // HTM data HADDR
      .HTMDHTRANS     (/*left_blank*/),     // HTM data HTRANS
      .HTMDHSIZE      (/*left_blank*/),     // HTM data HSIZE
      .HTMDHBURST     (/*left_blank*/),     // HTM data HBURST
      .HTMDHPROT      (/*left_blank*/),     // HTM data HPROT
      .HTMDHWDATA     (/*left_blank*/),     // HTM data HWDATA
      .HTMDHWRITE     (/*left_blank*/),     // HTM data HWRITE
      .HTMDHRDATA     (/*left_blank*/),     // HTM data HRDATA
      .HTMDHREADY     (/*left_blank*/),     // HTM data HREADY
      .HTMDHRESP      (/*left_blank*/),     // HTM data HRESP

      // AHB I-Code bus
      .HADDRI         (haddri),             // I-CODE bus address
      .HTRANSI        (htransi),            // I-CODE bus transfer type
      .HSIZEI         (hsizei),             // I-CODE bus transfer size
      .HBURSTI        (hbursti),            // I-CODE bus burst length
      .HPROTI         (hproti),             // i-code bus protection
      .MEMATTRI       (memattri),           // I-CODE bus memory attributes

      // AHB D-Code bus
      .HADDRD         (haddrd),             // D-CODE bus address
      .HTRANSD        (htransd),            // D-CODE bus transfer type
      .HSIZED         (hsized),             // D-CODE bus transfer size
      .HWRITED        (hwrited),            // D-CODE bus write not read
      .HBURSTD        (hburstd),            // D-CODE bus burst length
      .HPROTD         (hprotd),             // D-CODE bus protection
      .MEMATTRD       (memattrd),           // D-CODE bus memory attributes
      .HMASTERD       (hmasterd),           // D-CODE bus master
      .HWDATAD        (hwdatad),            // D-CODE bus write data
      .EXREQD         (exreqd),             // D-CODE bus exclusive request

      // AHB System bus
      .HADDRS         (haddrs),             // System bus address
      .HTRANSS        (htranss),            // System bus transfer type
      .HSIZES         (hsizes),             // System bus transfer size
      .HWRITES        (hwrites),            // System bus write not read
      .HBURSTS        (hbursts),            // System bus burst length
      .HPROTS         (hprots),             // System bus protection
      .HMASTLOCKS     (hmastlocks),         // System bus lock
      .MEMATTRS       (/*left_blank*/),     // System bus memory attributes
      .HMASTERS       (/*left_blank*/),     // System bus master
      .HWDATAS        (hwdatas),            // System bus write data
      .EXREQS         (/*left_blank*/),     // System bus exclusive request

      // Status
      .BRCHSTAT       (/*left_blank*/),     // Branch State
      .HALTED         (/*left_blank*/),     // The processor is halted
      .DBGRESTARTED   (/*left_blank*/),     // Debug Restart interface handshaking
      .LOCKUP         (lockup),             // The processor is locked up
      .SLEEPING       (/*left_blank*/),     // The processor is in sleep mdoe (sleep/deep sleep)
      .SLEEPDEEP      (/*left_blank*/),     // The processor is in deep sleep mode
      .SLEEPHOLDACKn  (/*left_blank*/),     // Acknowledge for SLEEPHOLDREQn
      .ETMINTNUM      (/*left_blank*/),     // Current exception number
      .ETMINTSTAT     (/*left_blank*/),     // Exception/Interrupt activation status
      .CURRPRI        (/*left_blank*/),     // Current exception priority
      .TRCENA         (/*left_blank*/),     // Trace Enable

      // Reset Request
      .SYSRESETREQ    (sysresetreq   ),     // System Reset Request

      // Events
      .TXEV           (/*left_blank*/),     // Transmit Event

      // Clock gating control
      .GATEHCLK       (/*left_blank*/),     // when high, HCLK can be turned off

      .WAKEUP         (/*left_blank*/),     // Active HIGH signal from WIC to the PMU that indicates a wake-up event has
                                            // occurred and the system requires clocks and power
      .WICENACK       (/*left_blank*/)      // Acknowledge for WICENREQ - WIC operation deep sleep mode
   );

  // ------------------------------------------------------------
  // - Interconnect package
  // ------------------------------------------------------------
   //BusMatrix instantiation
   BusMatrix4x3 U_BUSMATRIX4X3 (

    // Common AHB signals
    .HCLK             (CLK),
    .HRESETn          (SYSRESETn),

    // System address remapping control
    .REMAP            ({4{1'b0}}),

    // Input port SI0 (inputs from master 0)
    .HSELSI0          (htranss[1]),
    .HADDRSI0         (haddrs),
    .HTRANSSI0        (htranss),
    .HWRITESI0        (hwrites),
    .HSIZESI0         (hsizes),
    .HBURSTSI0        (hbursts),
    .HPROTSI0         (hprots),
    .HMASTERSI0       (4'b0000),
    .HWDATASI0        (hwdatas),
    .HMASTLOCKSI0     (1'b0),
    .HREADYSI0        (hreadys),
    .HAUSERSI0        ({32{1'b0}}),
    .HWUSERSI0        ({32{1'b0}}),

    
    // Input port SI1 (inputs from master 1)
    .HSELSI1          (htransd[1]),
    .HADDRSI1         (haddrd),
    .HTRANSSI1        (htransd),
    .HWRITESI1        (hwrited),
    .HSIZESI1         (hsized),
    .HBURSTSI1        (hburstd),
    .HPROTSI1         (hprotd),
    .HMASTERSI1       (4'b0001),
    .HWDATASI1        (hwdatad),
    .HMASTLOCKSI1     (1'b0),
    .HREADYSI1        (hreadyd),
    .HAUSERSI1        ({32{1'b0}}),
    .HWUSERSI1        ({32{1'b0}}),

    // Input port SI2 (inputs from master 2)
    .HSELSI2          (htransi[1]),
    .HADDRSI2         (haddri),
    .HTRANSSI2        (htransi),
    .HWRITESI2        (1'b0),
    .HSIZESI2         (hsizei),
    .HBURSTSI2        (hbursti),
    .HPROTSI2         (hproti),
    .HMASTERSI2       (4'b0010),
    .HWDATASI2        ({32{1'b0}}),
    .HMASTLOCKSI2     (1'b0),
    .HREADYSI2        (hreadyi),
    .HAUSERSI2        ({32{1'b0}}),
    .HWUSERSI2        ({32{1'b0}}),

    // Input port SI3 (inputs from DMA master)
    .HSELSI3          (dma_htrans[1]),
    .HADDRSI3         (dma_haddr),
    .HTRANSSI3        (dma_htrans),
    .HWRITESI3        (dma_hwrite),
    .HSIZESI3         (dma_hsize),
    .HBURSTSI3        (dma_hburst),
    .HPROTSI3         (dma_hprot),
    .HMASTERSI3       (dma_hmaster),
    .HWDATASI3        (dma_hwdata),
    .HMASTLOCKSI3     (dma_hmastlock),
    .HREADYSI3        (dma_hready),
    .HAUSERSI3        (dma_hauser),
    .HWUSERSI3        (dma_hwuser),

    // Output port MI0 (inputs from slave 0)
    .HRDATAMI0        (hrdatami0),
    .HREADYOUTMI0     (hreadyoutmi0),
    .HRESPMI0         (hrespmi0),
    .HRUSERMI0        (32'b0),

    // Output port MI1 (inputs from slave 1)
    .HRDATAMI1        (hrdatami1),
    .HREADYOUTMI1     (hreadyoutmi1),
    .HRESPMI1         (hrespmi1),
    .HRUSERMI1        (32'b0),

    // Output port MI2 (inputs from slave 2)
    .HRDATAMI2        (hrdatami2),
    .HREADYOUTMI2     (hreadyoutmi2),
    .HRESPMI2         (hrespmi2),
    .HRUSERMI2        (32'b0),

    // Scan test dummy signals; not connected until scan insertion
    .SCANENABLE       (1'b0),   // Scan Test Mode Enable
    .SCANINHCLK       (1'b0),   // Scan Chain Input


    // Output port MI0 (outputs to slave 0)
    .HSELMI0          (hselmi0),
    .HADDRMI0         (haddrmi0),
    .HTRANSMI0        (htransmi0),
    .HWRITEMI0        (hwritemi0),
    .HSIZEMI0         (hsizemi0),
    .HBURSTMI0        (hburstmi0),
    .HPROTMI0         (hprotmi0),
    .HMASTERMI0       (hmastermi0),
    .HWDATAMI0        (hwdatami0),
    .HMASTLOCKMI0     (hmastlockmi0),
    .HREADYMUXMI0     (hreadymi0),
    .HAUSERMI0        (hausermi0),
    .HWUSERMI0        (hwusermi0),

    // Output port MI1 (outputs to slave 1)
    .HSELMI1          (hselmi1),
    .HADDRMI1         (haddrmi1),
    .HTRANSMI1        (htransmi1),
    .HWRITEMI1        (hwritemi1),
    .HSIZEMI1         (hsizemi1),
    .HBURSTMI1        (hburstmi1),
    .HPROTMI1         (hprotmi1),
    .HMASTERMI1       (hmastermi1),
    .HWDATAMI1        (hwdatami1),
    .HMASTLOCKMI1     (hmastlockmi1),
    .HREADYMUXMI1     (hreadymi1),
    .HAUSERMI1        (hausermi1),
    .HWUSERMI1        (hwusermi1),

    // Output port MI2 (outputs to slave 2)
    .HSELMI2          (hselmi2),
    .HADDRMI2         (haddrmi2),
    .HTRANSMI2        (htransmi2),
    .HWRITEMI2        (hwritemi2),
    .HSIZEMI2         (hsizemi2),
    .HBURSTMI2        (hburstmi2),
    .HPROTMI2         (hprotmi2),
    .HMASTERMI2       (hmastermi2),
    .HWDATAMI2        (hwdatami2),
    .HMASTLOCKMI2     (hmastlockmi2),
    .HREADYMUXMI2     (hreadymi2),
    .HAUSERMI2        (hausermi2),
    .HWUSERMI2        (hwusermi2),

    // Input port SI0 (outputs to master 0)
    .HRDATASI0        (hrdatas),
    .HREADYOUTSI0     (hreadys),
    .HRESPSI0         (),
    .HRUSERSI0        (),

    // Input port SI1 (outputs to master 1)
    .HRDATASI1        (hrdatad),
    .HREADYOUTSI1     (hreadyd),
    .HRESPSI1         (),
    .HRUSERSI1        (),

     // Input port SI2 (outputs to master 2)
    .HRDATASI2        (hrdatai),
    .HREADYOUTSI2     (hreadyi),
    .HRESPSI2         (),
    .HRUSERSI2        (),

    // Input port SI3 (outputs to DMA master)
    .HRDATASI3        (dma_hrdata),
    .HREADYOUTSI3     (dma_hready),
    .HRESPSI3         (dma_hresp),
    .HRUSERSI3        (dma_hruser),

    // Scan test dummy signals; not connected until scan insertion
    .SCANOUTHCLK      ()  
);

assign hrespmi0     = {1'b0,hresp};
cmsdk_ahb_to_sram #(.AW (AW)) U_AHB_TO_SRAM (
         .HCLK                    (CLK)
        ,.HRESETn                 (SYSRESETn)
        ,.HSEL                    (hselmi0)
        ,.HREADY                  (hreadymi0)
        ,.HTRANS                  (htransmi0)
        ,.HSIZE                   (hsizemi0)
        ,.HWRITE                  (hwritemi0)
        ,.HADDR                   (haddrmi0[AW -1: 0])
        ,.HWDATA                  (hwdatami0)
        ,.HREADYOUT               (hreadyoutmi0)
        ,.HRESP                   (hresp)
        ,.HRDATA                  (hrdatami0)
        
        ,.SRAMRDATA               (SRAMRDATA)
        ,.SRAMADDR                (SRAMADDR)
        ,.SRAMWEN                 (SRAMWREN)
        ,.SRAMWDATA               (SRAMWDATA)
        ,.SRAMCS                  (SRAMCS)
);

cmsdk_fpga_sram #(.AW (AW -2)) U_FPGA_AHB2SRAM (
        // Inputs
         .CLK                     (CLK)
        ,.ADDR                    (SRAMADDR)
        ,.WDATA                   (SRAMWDATA)
        ,.WREN                    (SRAMWREN)
        ,.CS                      (SRAMCS)
         
        // Outputs
        ,.RDATA                   (SRAMRDATA)
);

//assign hreadyoutmi1 = 1'h0;
//assign hrdatami1    = 32'h0;
//assign hrespmi2     = {1'h0,GPIO0_HRESP};
assign apb_int[31:4]= 28'h0;
assign apb_int[0]   = UART0TXINT_o | UART0RXINT_o;
assign apb_int[1]   = UART0TXOVRINT_o | UART0RXOVRINT_o;
assign apb_int[2]   = I2SINT_o;
assign apb_int[3]   = SPIINT_o;


assign hrespmi1     = {1'h0,apb_hresp};
  // ------------------------------------------------------------
  // AHB to APB bridge
  // ------------------------------------------------------------
  p_beid_interconnect_f0_ahb_to_apb #(
      .ADDRWIDTH(16)
     ,.REGISTER_RDATA(1)
     ,.REGISTER_WDATA(1)
) U_AHB_TO_APB (
     .HCLK(       CLK               ),
     .HRESETn(    SYSRESETn         ),
     .PCLKEN(     1'b1              ),

     .HSEL(       hselmi1           ),
     .HADDR(      haddrmi1[15:0]    ),
     .HTRANS(     htransmi1         ),
     .HSIZE(      hsizemi1          ),
     .HPROT(      hprotmi1          ),
     .HWRITE(     hwritemi1         ),
     .HREADY(     hreadymi1         ),
     .HWDATA(     hwdatami1         ),

     .HREADYOUT(  hreadyoutmi1      ),
     .HRDATA(     hrdatami1         ),
     .HRESP(      apb_hresp         ),

     .PADDR(      ahb2apb_paddr     ),
     .PENABLE(    ahb2apb_penable   ),
     .PWRITE(     ahb2apb_pwrite    ),
     .PSTRB(      ahb2apb_pstrb     ),
     .PPROT(      ahb2apb_pprot     ),
     .PWDATA(     ahb2apb_pwdata    ),
     .PSEL(       ahb2apb_psel      ),

     .APBACTIVE(  APBQACTIVE        ),

     .PRDATA(     ahb2apb_prdata    ),
     .PREADY(     ahb2apb_pready    ),
     .PSLVERR(    ahb2apb_pslverr   )
  );

  // ------------------------------------------------------------
  // APB Multiplexer
  // ------------------------------------------------------------
  p_beid_interconnect_f0_apb_slave_mux #(
      .PORT0_ENABLE(1)
     ,.PORT1_ENABLE(1)
     ,.PORT2_ENABLE(1)
     ,.PORT3_ENABLE(1)
     ,.PORT4_ENABLE(1)
     ,.PORT5_ENABLE(1)
     ,.PORT6_ENABLE(1)
     ,.PORT7_ENABLE(1)
     ,.PORT8_ENABLE(1)
     ,.PORT9_ENABLE(1)
     ,.PORT10_ENABLE(1)
     ,.PORT11_ENABLE(1)
     ,.PORT12_ENABLE(1)
     ,.PORT13_ENABLE(1)
     ,.PORT14_ENABLE(1)
     ,.PORT15_ENABLE(1)
)  U_APB_SLAVE_MUX (
     .DECODE4BIT( ahb2apb_paddr[15:12] ),
     .PSEL(       ahb2apb_psel         ),

     .PSEL0(      APBTARGEXP0PSEL      ),
     .PREADY0(    APBTARGEXP0PREADY    ),
     .PRDATA0(    APBTARGEXP0PRDATA    ),
     .PSLVERR0(   APBTARGEXP0PSLVERR   ),

     .PSEL1(      APBTARGEXP1PSEL      ),
     .PREADY1(    APBTARGEXP1PREADY    ),
     .PRDATA1(    APBTARGEXP1PRDATA    ),
     .PSLVERR1(   APBTARGEXP1PSLVERR   ),

     .PSEL2(      APBTARGEXP2PSEL      ),
     .PREADY2(    APBTARGEXP2PREADY    ),
     .PRDATA2(    APBTARGEXP2PRDATA    ),
     .PSLVERR2(   APBTARGEXP2PSLVERR   ),

     .PSEL3(      APBTARGEXP3PSEL      ),
     .PREADY3(    APBTARGEXP3PREADY    ),
     .PRDATA3(    APBTARGEXP3PRDATA    ),
     .PSLVERR3(   APBTARGEXP3PSLVERR   ),

     .PSEL4(      APBTARGEXP4PSEL      ),
     .PREADY4(    APBTARGEXP4PREADY    ),
     .PRDATA4(    APBTARGEXP4PRDATA    ),
     .PSLVERR4(   APBTARGEXP4PSLVERR   ),

     .PSEL5(      APBTARGEXP5PSEL      ),
     .PREADY5(    APBTARGEXP5PREADY    ),
     .PRDATA5(    APBTARGEXP5PRDATA    ),
     .PSLVERR5(   APBTARGEXP5PSLVERR   ),

     .PSEL6(      APBTARGEXP6PSEL      ),
     .PREADY6(    APBTARGEXP6PREADY    ),
     .PRDATA6(    APBTARGEXP6PRDATA    ),
     .PSLVERR6(   APBTARGEXP6PSLVERR   ),

     .PSEL7(      APBTARGEXP7PSEL      ),
     .PREADY7(    APBTARGEXP7PREADY    ),
     .PRDATA7(    APBTARGEXP7PRDATA    ),
     .PSLVERR7(   APBTARGEXP7PSLVERR   ),

     .PSEL8(      APBTARGEXP8PSEL      ),
     .PREADY8(    APBTARGEXP8PREADY    ),
     .PRDATA8(    APBTARGEXP8PRDATA    ),
     .PSLVERR8(   APBTARGEXP8PSLVERR   ),

     .PSEL9(      APBTARGEXP9PSEL      ),
     .PREADY9(    APBTARGEXP9PREADY    ),
     .PRDATA9(    APBTARGEXP9PRDATA    ),
     .PSLVERR9(   APBTARGEXP9PSLVERR   ),

     .PSEL10(     APBTARGEXP10PSEL      ),
     .PREADY10(   APBTARGEXP10PREADY    ),
     .PRDATA10(   APBTARGEXP10PRDATA    ),
     .PSLVERR10(  APBTARGEXP10PSLVERR   ),

     .PSEL11(     APBTARGEXP11PSEL      ),
     .PREADY11(   APBTARGEXP11PREADY    ),
     .PRDATA11(   APBTARGEXP11PRDATA    ),
     .PSLVERR11(  APBTARGEXP11PSLVERR   ),

     .PSEL12(     APBTARGEXP12PSEL      ),
     .PREADY12(   APBTARGEXP12PREADY    ),
     .PRDATA12(   APBTARGEXP12PRDATA    ),
     .PSLVERR12(  APBTARGEXP12PSLVERR   ),

     .PSEL13(     APBTARGEXP13PSEL      ),
     .PREADY13(   APBTARGEXP13PREADY    ),
     .PRDATA13(   APBTARGEXP13PRDATA    ),
     .PSLVERR13(  APBTARGEXP13PSLVERR   ),

     .PSEL14(     APBTARGEXP14PSEL      ),
     .PREADY14(   APBTARGEXP14PREADY    ),
     .PRDATA14(   APBTARGEXP14PRDATA    ),
     .PSLVERR14(  APBTARGEXP14PSLVERR   ),

     .PSEL15(     APBTARGEXP15PSEL      ),
     .PREADY15(   APBTARGEXP15PREADY    ),
     .PRDATA15(   APBTARGEXP15PRDATA    ),
     .PSLVERR15(  APBTARGEXP15PSLVERR   ),

     .PREADY(     ahb2apb_pready        ),
     .PRDATA(     ahb2apb_prdata        ),
     .PSLVERR(    ahb2apb_pslverr       )
  );

  //-------------------------
  //UART0
  cmsdk_apb_uart U_CMSDK_APB_UART0 (
    .PCLK(CLK),                   // Clock
    .PCLKG(CLK),                  // Gated Clock
    .PRESETn(SYSRESETn),          // Reset

    .PSEL(APBTARGEXP4PSEL),       // Device select
    .PADDR(ahb2apb_paddr[11:2]),  // Address [11:2]
    .PENABLE(ahb2apb_penable),    // Transfer control
    .PWRITE(ahb2apb_pwrite),      // Write control
    .PWDATA(ahb2apb_pwdata),      // Write data [31:0]

    .ECOREVNUM(4'd0),             // Engineering-change-order revision bits [3:0]

    .PRDATA(APBTARGEXP4PRDATA),   // Read data [31:0]
    .PREADY(APBTARGEXP4PREADY),   // Device ready
    .PSLVERR(APBTARGEXP4PSLVERR), // Device error response

    .RXD(UART0RXD_i),             // Serial input
    .TXD(UART0TXD_o),             // Transmit data output
    .TXEN(UART0TXEN_o),           // Transmit enabled
    .BAUDTICK(UART0BAUDTICK_o),   // Baud rate (x16) Tick

    .TXINT(UART0TXINT_o),         // Transmit Interrupt
    .RXINT(UART0RXINT_o),         // Receive Interrupt
    .TXOVRINT(UART0TXOVRINT_o),   // Transmit overrun Interrupt
    .RXOVRINT(UART0RXOVRINT_o),   // Receive overrun Interrupt
    .UARTINT(UART0UARTINT_o)      // Combined interrupt
  );

  //-------------------------
  // APB default responses for unused slots
  //-------------------------
  assign APBTARGEXP0PREADY  = 1'b1;
  assign APBTARGEXP0PRDATA  = 32'h0;
  assign APBTARGEXP0PSLVERR = 1'b0;
  assign APBTARGEXP1PREADY  = 1'b1;
  assign APBTARGEXP1PRDATA  = 32'h0;
  assign APBTARGEXP1PSLVERR = 1'b0;
  assign APBTARGEXP2PREADY  = 1'b1;
  assign APBTARGEXP2PRDATA  = 32'h0;
  assign APBTARGEXP2PSLVERR = 1'b0;
  assign APBTARGEXP3PREADY  = 1'b1;
  assign APBTARGEXP3PRDATA  = 32'h0;
  assign APBTARGEXP3PSLVERR = 1'b0;
  assign APBTARGEXP5PREADY  = 1'b1;
  assign APBTARGEXP5PRDATA  = 32'h0;
  assign APBTARGEXP5PSLVERR = 1'b0;
  assign APBTARGEXP6PREADY  = 1'b1;
  assign APBTARGEXP6PRDATA  = 32'h0;
  assign APBTARGEXP6PSLVERR = 1'b0;
  assign APBTARGEXP7PREADY  = 1'b1;
  assign APBTARGEXP7PRDATA  = 32'h0;
  assign APBTARGEXP7PSLVERR = 1'b0;
  assign APBTARGEXP13PREADY  = 1'b1;
  assign APBTARGEXP13PRDATA  = 32'h0;
  assign APBTARGEXP13PSLVERR = 1'b0;
  assign APBTARGEXP14PREADY  = 1'b1;
  assign APBTARGEXP14PRDATA  = 32'h0;
  assign APBTARGEXP14PSLVERR = 1'b0;
  assign APBTARGEXP15PREADY  = 1'b1;
  assign APBTARGEXP15PRDATA  = 32'h0;
  assign APBTARGEXP15PSLVERR = 1'b0;

  //-------------------------
  // I2S microphone capture at 0x4000_8000
  //-------------------------
  apb_i2s_mic U_APB_I2S_MIC (
    .PCLK(CLK),
    .PRESETn(SYSRESETn),
    .PSEL(APBTARGEXP8PSEL),
    .PADDR(ahb2apb_paddr[11:2]),
    .PENABLE(ahb2apb_penable),
    .PWRITE(ahb2apb_pwrite),
    .PWDATA(ahb2apb_pwdata),
    .PRDATA(APBTARGEXP8PRDATA),
    .PREADY(APBTARGEXP8PREADY),
    .PSLVERR(APBTARGEXP8PSLVERR),
    .MIC_SD(I2S_SD_i),
    .MIC_SCK(I2S_SCK_o),
    .MIC_WS(I2S_WS_o),
    .IRQ(I2SINT_o),
    .FIFO_LEVEL(i2s_fifo_level),
    .OVERFLOW(i2s_overflow),
    .STREAM_READY(adpcm_stream_ready),
    .STREAM_VALID(adpcm_stream_valid),
    .STREAM_SAMPLE(adpcm_stream_sample)
  );

  //-------------------------
  // IMA-ADPCM hardware encoder at 0x4000_9000
  //-------------------------
  apb_adpcm_ima U_APB_ADPCM_IMA (
    .PCLK(CLK),
    .PRESETn(SYSRESETn),
    .PSEL(APBTARGEXP9PSEL),
    .PADDR(ahb2apb_paddr[11:2]),
    .PENABLE(ahb2apb_penable),
    .PWRITE(ahb2apb_pwrite),
    .PWDATA(ahb2apb_pwdata),
    .PRDATA(APBTARGEXP9PRDATA),
    .PREADY(APBTARGEXP9PREADY),
    .PSLVERR(APBTARGEXP9PSLVERR),
    .CODE_VALID(adpcm_valid),
    .STREAM_VALID(adpcm_stream_valid),
    .STREAM_SAMPLE(adpcm_stream_sample),
    .STREAM_READY(adpcm_stream_ready),
    .FIFO_BLOCKS(adpcm_fifo_blocks),
    .OVERFLOW(adpcm_overflow),
    .CAPTURE_VALID(dma_stream_valid),
    .CAPTURE_DATA(dma_stream_data),
    .CAPTURE_LAST(dma_stream_last),
    .CAPTURE_READY(dma_stream_ready)
  );

  //-------------------------
  // SPI flash master at 0x4000_A000
  //-------------------------
  apb_spi_flash U_APB_SPI_FLASH (
    .PCLK(CLK),
    .PRESETn(SYSRESETn),
    .PSEL(APBTARGEXP10PSEL),
    .PADDR(ahb2apb_paddr[11:2]),
    .PENABLE(ahb2apb_penable),
    .PWRITE(ahb2apb_pwrite),
    .PWDATA(ahb2apb_pwdata),
    .PRDATA(APBTARGEXP10PRDATA),
    .PREADY(APBTARGEXP10PREADY),
    .PSLVERR(APBTARGEXP10PSLVERR),
    .SPI_SCK(SPI_SCK_o),
    .SPI_CS_N(SPI_CS_N_o),
    .SPI_MOSI(SPI_MOSI_o),
    .SPI_MISO(SPI_MISO_i),
    .IRQ(SPIINT_o),
    .BUSY(spi_busy)
  );

  //-------------------------
  // Audio DMA control at 0x4000_B000
  //-------------------------
  apb_audio_dma_master U_APB_AUDIO_DMA_MASTER (
    .PCLK(CLK),
    .PRESETn(SYSRESETn),
    .PSEL(APBTARGEXP11PSEL),
    .PADDR(ahb2apb_paddr[11:2]),
    .PENABLE(ahb2apb_penable),
    .PWRITE(ahb2apb_pwrite),
    .PWDATA(ahb2apb_pwdata),
    .PRDATA(APBTARGEXP11PRDATA),
    .PREADY(APBTARGEXP11PREADY),
    .PSLVERR(APBTARGEXP11PSLVERR),
    .STREAM_VALID(dma_stream_valid),
    .STREAM_DATA(dma_stream_data),
    .STREAM_LAST(dma_stream_last),
    .STREAM_READY(dma_stream_ready),
    .OVERFLOW(dma_overflow),
    .HADDR(dma_haddr),
    .HTRANS(dma_htrans),
    .HWRITE(dma_hwrite),
    .HSIZE(dma_hsize),
    .HBURST(dma_hburst),
    .HPROT(dma_hprot),
    .HMASTER(dma_hmaster),
    .HWDATA(dma_hwdata),
    .HMASTLOCK(dma_hmastlock),
    .HAUSER(dma_hauser),
    .HWUSER(dma_hwuser),
    .HREADYOUT(dma_hready),
    .HRESP(dma_hresp),
    .HRDATA(dma_hrdata),
    .HRUSER(dma_hruser)
  );

  //-------------------------
  // Button status at 0x4000_C000
  //-------------------------
  apb_button_ctrl U_APB_BUTTON_CTRL (
    .PCLK(CLK),
    .PRESETn(SYSRESETn),
    .PSEL(APBTARGEXP12PSEL),
    .PADDR(ahb2apb_paddr[11:2]),
    .PENABLE(ahb2apb_penable),
    .PWRITE(ahb2apb_pwrite),
    .PWDATA(ahb2apb_pwdata),
    .PRDATA(APBTARGEXP12PRDATA),
    .PREADY(APBTARGEXP12PREADY),
    .PSLVERR(APBTARGEXP12PSLVERR),
    .KEY0_N(KEY0_N_i)
  );

  //-------------------------
  // SDRAM slave on AHB MI2 at 0x2001_0000 - 0x2080_FFFF
  //-------------------------
  ahb_sdram_slave U_AHB_SDRAM_SLAVE (
    .HCLK(CLK),
    .HRESETn(SYSRESETn),
    .HSEL(hselmi2),
    .HREADY(hreadymi2),
    .HTRANS(htransmi2),
    .HADDR(haddrmi2),
    .HWRITE(hwritemi2),
    .HSIZE(hsizemi2),
    .HWDATA(hwdatami2),
    .HRDATA(hrdatami2),
    .HREADYOUT(hreadyoutmi2),
    .HRESP(hrespmi2),
    .DRAM_ADDR(DRAM_ADDR_o),
    .DRAM_BA(DRAM_BA_o),
    .DRAM_CAS_N(DRAM_CAS_N_o),
    .DRAM_CKE(DRAM_CKE_o),
    .DRAM_CLK(DRAM_CLK_o),
    .DRAM_CS_N(DRAM_CS_N_o),
    .DRAM_DQ(DRAM_DQ_io),
    .DRAM_LDQM(DRAM_LDQM_o),
    .DRAM_RAS_N(DRAM_RAS_N_o),
    .DRAM_UDQM(DRAM_UDQM_o),
    .DRAM_WE_N(DRAM_WE_N_o)
  );

  assign LED_o = {spi_busy, dma_overflow, adpcm_fifo_blocks[2:0],
                  i2s_overflow, adpcm_valid, I2SINT_o, SPIINT_o, UART0TXD_o};

endmodule
