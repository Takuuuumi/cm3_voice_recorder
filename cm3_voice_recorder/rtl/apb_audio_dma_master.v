`timescale 1ns/1ps

module apb_audio_dma_master #(
  parameter MEM_BYTES   = 8388608,
  parameter BLOCK_ALIGN = 256,
  parameter BASE_ADDR   = 32'h2001_0000
) (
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

  input  wire        STREAM_VALID,
  input  wire [7:0]  STREAM_DATA,
  input  wire        STREAM_LAST,
  output wire        STREAM_READY,
  output wire        OVERFLOW,

  output wire [31:0] HADDR,
  output wire [1:0]  HTRANS,
  output wire        HWRITE,
  output wire [2:0]  HSIZE,
  output wire [2:0]  HBURST,
  output wire [3:0]  HPROT,
  output wire [3:0]  HMASTER,
  output wire [31:0] HWDATA,
  output wire        HMASTLOCK,
  output wire [31:0] HAUSER,
  output wire [31:0] HWUSER,
  input  wire        HREADYOUT,
  input  wire [1:0]  HRESP,
  input  wire [31:0] HRDATA,
  input  wire [31:0] HRUSER
);

  localparam S_IDLE = 1'b0;
  localparam S_WRITE = 1'b1;

  reg        enable;
  reg        overflow;
  reg [23:0] wr_byte_addr;
  reg [15:0] wr_block_count;
  reg        state;
  reg        write_issued;
  reg        stream_last_r;

  reg [31:0] haddr_r;
  reg [31:0] hwdata_r;

  wire apb_wr = PSEL & PENABLE & PWRITE;
  wire full   = (wr_byte_addr == MEM_BYTES);
  wire [31:0] next_addr_full = BASE_ADDR + {8'h00, wr_byte_addr};
  wire [1:0] next_addr_lsb = next_addr_full[1:0];

  assign PREADY    = 1'b1;
  assign PSLVERR   = 1'b0;
  assign STREAM_READY = enable & ~full & (state == S_IDLE);
  assign OVERFLOW  = overflow;

  assign HADDR     = haddr_r;
  assign HTRANS    = (state == S_WRITE) ? 2'b10 : 2'b00;
  assign HWRITE    = 1'b1;
  assign HSIZE     = 3'b000;
  assign HBURST    = 3'b000;
  assign HPROT     = 4'b0011;
  assign HMASTER   = 4'b0011;
  assign HWDATA    = hwdata_r;
  assign HMASTLOCK = 1'b0;
  assign HAUSER    = 32'h0000_0000;
  assign HWUSER    = 32'h0000_0000;

  always @(*) begin
    case (PADDR[5:2])
      4'h0: PRDATA = {28'h0, full, overflow, STREAM_READY, enable};
      4'h1: PRDATA = {8'h0, wr_byte_addr};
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
      wr_byte_addr   <= 24'd0;
      wr_block_count <= 16'd0;
      state          <= S_IDLE;
      write_issued   <= 1'b0;
      stream_last_r  <= 1'b0;
      haddr_r        <= BASE_ADDR;
      hwdata_r       <= 32'h0;
    end else begin
      if (apb_wr && (PADDR[5:2] == 4'h0)) begin
        enable <= PWDATA[0];
        if (PWDATA[1]) begin
          wr_byte_addr   <= 24'd0;
          wr_block_count <= 16'd0;
        end
        if (PWDATA[2])
          overflow <= 1'b0;
      end

      if (STREAM_VALID && enable && full)
        overflow <= 1'b1;

      case (state)
        S_IDLE: begin
          if (STREAM_VALID && STREAM_READY) begin
            haddr_r <= next_addr_full;
            stream_last_r <= STREAM_LAST;
            case (next_addr_lsb)
              2'b00: hwdata_r <= {24'h0, STREAM_DATA};
              2'b01: hwdata_r <= {16'h0, STREAM_DATA, 8'h0};
              2'b10: hwdata_r <= {8'h0, STREAM_DATA, 16'h0};
              default: hwdata_r <= {STREAM_DATA, 24'h0};
            endcase
            write_issued <= 1'b0;
            state <= S_WRITE;
          end
        end

        S_WRITE: begin
          if (!write_issued) begin
            write_issued <= 1'b1;
          end else if (HREADYOUT) begin
            wr_byte_addr <= wr_byte_addr + 24'd1;
            if (stream_last_r)
              wr_block_count <= wr_block_count + 16'd1;
            stream_last_r <= 1'b0;
            write_issued <= 1'b0;
            state <= S_IDLE;
          end
        end

        default: begin
          write_issued <= 1'b0;
          state <= S_IDLE;
        end
      endcase
    end
  end

endmodule
