`timescale 1ns/1ps

module audio_capture_dma_buf #(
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

  input  wire        CAPTURE_VALID,
  input  wire [7:0]  CAPTURE_DATA,
  input  wire        CAPTURE_LAST,
  output wire        CAPTURE_READY,
  output wire        OVERFLOW
);

  localparam ADDR_W = 23;
  localparam COUNT_W = 24;
  localparam WORDS = MEM_BYTES / 4;
  localparam WORD_ADDR_W = ADDR_W - 2;

  reg               enable;
  reg               overflow;
  reg [COUNT_W-1:0] wr_byte_addr;
  reg [15:0]        wr_block_count;

  reg [31:0] mem [0:WORDS-1];

  wire [WORD_ADDR_W-1:0] ahb_word_addr = HADDR[ADDR_W-1:2];
  wire [WORD_ADDR_W-1:0] wr_word_addr = wr_byte_addr[ADDR_W-1:2];
  wire [1:0] wr_lane = wr_byte_addr[1:0];

  wire apb_wr = PSEL & PENABLE & PWRITE;
  wire full = (wr_byte_addr == MEM_BYTES);
  wire capture_fire = CAPTURE_VALID & CAPTURE_READY;

  assign HREADYOUT = 1'b1;
  assign HRESP     = 2'b00;
  assign PREADY    = 1'b1;
  assign PSLVERR   = 1'b0;
  assign CAPTURE_READY = enable & ~full;
  assign OVERFLOW  = overflow;

  always @(posedge HCLK) begin
    if (HSEL && HREADY && HTRANS[1] && !HWRITE)
      HRDATA <= mem[ahb_word_addr];
  end

  always @(*) begin
    case (PADDR[5:2])
      4'h0: PRDATA = {28'h0, full, overflow, CAPTURE_READY, enable};
      4'h1: PRDATA = wr_byte_addr;
      4'h2: PRDATA = {16'h0, wr_block_count};
      4'h3: PRDATA = MEM_BYTES;
      4'h4: PRDATA = BLOCK_ALIGN;
      default: PRDATA = 32'h0;
    endcase
  end

  always @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      enable         <= 1'b0;
      overflow       <= 1'b0;
      wr_byte_addr   <= {COUNT_W{1'b0}};
      wr_block_count <= 16'd0;
    end else begin
      if (apb_wr && (PADDR[5:2] == 4'h0)) begin
        enable <= PWDATA[0];
        if (PWDATA[1]) begin
          wr_byte_addr   <= {COUNT_W{1'b0}};
          wr_block_count <= 16'd0;
        end
        if (PWDATA[2])
          overflow <= 1'b0;
      end

      if (CAPTURE_VALID && enable && ~CAPTURE_READY)
        overflow <= 1'b1;

      if (capture_fire) begin
        case (wr_lane)
          2'd0: mem[wr_word_addr][7:0]   <= CAPTURE_DATA;
          2'd1: mem[wr_word_addr][15:8]  <= CAPTURE_DATA;
          2'd2: mem[wr_word_addr][23:16] <= CAPTURE_DATA;
          2'd3: mem[wr_word_addr][31:24] <= CAPTURE_DATA;
        endcase
        wr_byte_addr <= wr_byte_addr + {{(COUNT_W-1){1'b0}}, 1'b1};
        if (CAPTURE_LAST)
          wr_block_count <= wr_block_count + 16'd1;
      end
    end
  end

endmodule
