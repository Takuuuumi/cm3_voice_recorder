`timescale 1ns/1ps

// Audio DMA path:
// ADPCM block bytes -> local DMA writer -> SDRAM controller
// CPU reads the same SDRAM region through the AHB slave window.
module audio_dma_sdram #(
  parameter MEM_BYTES   = 8388608,
  parameter BLOCK_ALIGN = 256
) (
  input  wire        HCLK,
  input  wire        HRESETn,
  input  wire        HSEL,
  input  wire        HREADY,
  input  wire [1:0]  HTRANS,
  input  wire [31:0] HADDR,
  input  wire        HWRITE,
  input  wire [2:0]  HSIZE,
  input  wire [31:0] HWDATA,
  output reg  [31:0] HRDATA,
  output wire        HREADYOUT,
  output wire [1:0]  HRESP,

  input  wire        PCLK,
  input  wire        PRESETn,
  input  wire        PSEL,
  input  wire [11:2] PADDR,
  input  wire        PENABLE,
  input  wire        PWRITE,
  input  wire [31:0] PWDATA,
  output reg  [31:0] PRDATA,
  output wire        PREADY,
  output wire        PSLVERR,

  input  wire        DMA_VALID,
  input  wire [7:0]  DMA_DATA,
  input  wire        DMA_LAST,
  output wire        DMA_READY,
  output wire        OVERFLOW,

  output wire [12:0] DRAM_ADDR,
  output wire [1:0]  DRAM_BA,
  output wire        DRAM_CAS_N,
  output wire        DRAM_CKE,
  output wire        DRAM_CLK,
  output wire        DRAM_CS_N,
  inout  wire [15:0] DRAM_DQ,
  output wire        DRAM_LDQM,
  output wire        DRAM_RAS_N,
  output wire        DRAM_UDQM,
  output wire        DRAM_WE_N
);

  localparam S_IDLE = 2'd0;
  localparam S_DMAW = 2'd1;
  localparam S_AHBR = 2'd2;

  reg               enable;
  reg               overflow;
  reg [23:0]        wr_byte_addr;
  reg [15:0]        wr_block_count;

  reg [1:0]         state;
  reg [24:0]        req_addr_word;
  reg [1:0]         req_byte_en;
  reg [15:0]        req_wdata;
  reg [1:0]         ahb_addr_lsb;

  reg               avs_read_r;
  reg               avs_write_r;
  reg [1:0]         avs_byteenable_r;
  reg [24:0]        avs_address_r;
  reg [15:0]        avs_writedata_r;

  wire        apb_wr  = PSEL & PENABLE & PWRITE;
  wire        full    = (wr_byte_addr == MEM_BYTES);
  wire        ahb_req = HSEL & HREADY & HTRANS[1] & ~HWRITE;
  wire [31:0] ahb_offset = HADDR - 32'h2001_0000;

  wire [15:0] avs_readdata;
  wire        avs_readdatavalid;
  wire        avs_waitrequest;

  assign HRESP      = 2'b00;
  assign HREADYOUT  = (state == S_AHBR) ? avs_readdatavalid : 1'b1;
  assign PREADY     = 1'b1;
  assign PSLVERR    = 1'b0;
  assign DMA_READY  = enable & ~full & (state == S_IDLE);
  assign OVERFLOW   = overflow;
  assign DRAM_CLK   = HCLK;

  altera_sdram_tri_controller #(
    .TRISTATE_EN(0),
    .NUM_CHIPSELECTS(1),
    .CNTRL_ADDR_WIDTH(25),
    .SDRAM_BANK_WIDTH(2),
    .SDRAM_ROW_WIDTH(13),
    .SDRAM_COL_WIDTH(10),
    .SDRAM_DATA_WIDTH(16),
    .CAS_LATENCY(2),
    .INIT_REFRESH(2),
    .REFRESH_PERIOD(196),
    .POWERUP_DELAY(1250),
    .T_RFC(2),
    .T_RP(1),
    .T_RCD(1),
    .T_WR(2),
    .MAX_REC_TIME(1)
  ) U_SDRAM_CTRL (
    .clk(HCLK),
    .rst_n(HRESETn),
    .avs_read(avs_read_r),
    .avs_write(avs_write_r),
    .avs_byteenable(avs_byteenable_r),
    .avs_address(avs_address_r),
    .avs_writedata(avs_writedata_r),
    .avs_readdata(avs_readdata),
    .avs_readdatavalid(avs_readdatavalid),
    .avs_waitrequest(avs_waitrequest),
    .tcm_grant(1'b0),
    .tcm_request(),
    .sdram_addr(DRAM_ADDR),
    .sdram_ba(DRAM_BA),
    .sdram_dq(DRAM_DQ),
    .sdram_dq_out(),
    .sdram_dq_in(16'h0000),
    .sdram_dq_oe(),
    .sdram_dqm({DRAM_UDQM, DRAM_LDQM}),
    .sdram_ras_n(DRAM_RAS_N),
    .sdram_cas_n(DRAM_CAS_N),
    .sdram_we_n(DRAM_WE_N),
    .sdram_cs_n(DRAM_CS_N),
    .sdram_cke(DRAM_CKE)
  );

  always @(*) begin
    case (PADDR[5:2])
      4'h0: PRDATA = {28'h0, full, overflow, DMA_READY, enable};
      4'h1: PRDATA = {8'h0, wr_byte_addr};
      4'h2: PRDATA = {16'h0, wr_block_count};
      4'h3: PRDATA = MEM_BYTES;
      4'h4: PRDATA = BLOCK_ALIGN;
      default: PRDATA = 32'h0;
    endcase
  end

  always @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      enable           <= 1'b0;
      overflow         <= 1'b0;
      wr_byte_addr     <= 24'd0;
      wr_block_count   <= 16'd0;
      state            <= S_IDLE;
      avs_read_r       <= 1'b0;
      avs_write_r      <= 1'b0;
      avs_byteenable_r <= 2'b00;
      avs_address_r    <= 25'd0;
      avs_writedata_r  <= 16'h0000;
      req_addr_word    <= 25'd0;
      req_byte_en      <= 2'b00;
      req_wdata        <= 16'h0000;
      ahb_addr_lsb     <= 2'b00;
      HRDATA           <= 32'h0;
    end else begin
      avs_read_r  <= 1'b0;
      avs_write_r <= 1'b0;

      if (apb_wr && (PADDR[5:2] == 4'h0)) begin
        enable <= PWDATA[0];
        if (PWDATA[1]) begin
          wr_byte_addr   <= 24'd0;
          wr_block_count <= 16'd0;
        end
        if (PWDATA[2])
          overflow <= 1'b0;
      end

      if (DMA_VALID && enable && ~DMA_READY)
        overflow <= 1'b1;

      case (state)
        S_IDLE: begin
          if (DMA_VALID && DMA_READY) begin
            req_addr_word <= wr_byte_addr[23:1];
            req_byte_en   <= wr_byte_addr[0] ? 2'b10 : 2'b01;
            req_wdata     <= wr_byte_addr[0] ? {DMA_DATA, 8'h00} : {8'h00, DMA_DATA};
            state         <= S_DMAW;
          end else if (ahb_req) begin
            req_addr_word <= ahb_offset[23:1];
            ahb_addr_lsb  <= HADDR[1:0];
            state         <= S_AHBR;
          end
        end

        S_DMAW: begin
          if (!avs_waitrequest) begin
            avs_write_r      <= 1'b1;
            avs_byteenable_r <= req_byte_en;
            avs_address_r    <= req_addr_word;
            avs_writedata_r  <= req_wdata;
            wr_byte_addr     <= wr_byte_addr + 24'd1;
            if (DMA_LAST)
              wr_block_count <= wr_block_count + 16'd1;
            state <= S_IDLE;
          end
        end

        S_AHBR: begin
          if (!avs_waitrequest && !avs_read_r) begin
            avs_read_r       <= 1'b1;
            avs_byteenable_r <= 2'b11;
            avs_address_r    <= req_addr_word;
          end

          if (avs_readdatavalid) begin
            case (ahb_addr_lsb)
              2'd0: HRDATA <= {24'h0, avs_readdata[7:0]};
              2'd1: HRDATA <= {16'h0, avs_readdata[15:8], 8'h0};
              default: HRDATA <= {24'h0, avs_readdata[7:0]};
            endcase
            state <= S_IDLE;
          end
        end

        default: state <= S_IDLE;
      endcase
    end
  end

endmodule
