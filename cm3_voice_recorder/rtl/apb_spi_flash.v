`timescale 1ns/1ps

module apb_spi_flash (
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

  output wire        SPI_SCK,
  output wire        SPI_CS_N,
  output wire        SPI_MOSI,
  input  wire        SPI_MISO,
  output wire        IRQ,
  output wire        BUSY
);

  reg        enable;
  reg        cs_n;
  reg [15:0] clk_div;
  reg [15:0] div_cnt;
  reg        sck;
  reg        mosi;
  reg        busy;
  reg        done_fall;
  reg        rx_valid;
  reg [2:0]  bit_cnt;
  reg [7:0]  tx_shift;
  reg [7:0]  rx_shift;
  reg [7:0]  rx_data;

  wire apb_wr = PSEL & PENABLE & PWRITE;
  wire apb_rd = PSEL & PENABLE & ~PWRITE;
  wire tx_write = apb_wr & (PADDR[5:2] == 4'h3);
  wire rx_read  = apb_rd & (PADDR[5:2] == 4'h4);
  wire [31:0] status_word = {20'h0, cs_n, 7'h0, rx_valid, 1'b1, busy};

  assign PREADY  = 1'b1;
  assign PSLVERR = 1'b0;
  assign SPI_SCK = sck;
  assign SPI_CS_N = cs_n;
  assign SPI_MOSI = mosi;
  assign IRQ = rx_valid;
  assign BUSY = busy;

  always @(*) begin
    case (PADDR[5:2])
      4'h0: PRDATA = {30'h0, cs_n, enable};
      4'h1: PRDATA = {16'h0, clk_div};
      4'h2: PRDATA = status_word;
      4'h3: PRDATA = {24'h0, tx_shift};
      4'h4: PRDATA = {24'h0, rx_data};
      default: PRDATA = 32'h0;
    endcase
  end

  always @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      enable   <= 1'b1;
      cs_n     <= 1'b1;
      clk_div  <= 16'd3;
      div_cnt  <= 16'h0;
      sck      <= 1'b0;
      mosi     <= 1'b0;
      busy     <= 1'b0;
      done_fall <= 1'b0;
      rx_valid <= 1'b0;
      bit_cnt  <= 3'h0;
      tx_shift <= 8'h0;
      rx_shift <= 8'h0;
      rx_data  <= 8'h0;
    end else begin
      if (rx_read)
        rx_valid <= 1'b0;

      if (apb_wr) begin
        case (PADDR[5:2])
          4'h0: begin
            enable <= PWDATA[0];
            cs_n   <= PWDATA[1];
          end
          4'h1: clk_div <= (PWDATA[15:0] == 16'h0) ? 16'd1 : PWDATA[15:0];
          default: begin end
        endcase
      end

      if (tx_write && enable && !busy) begin
        busy     <= 1'b1;
        done_fall <= 1'b0;
        rx_valid <= 1'b0;
        sck      <= 1'b0;
        div_cnt  <= 16'h0;
        bit_cnt  <= 3'd7;
        tx_shift <= PWDATA[7:0];
        rx_shift <= 8'h0;
        mosi     <= PWDATA[7];
      end else if (busy) begin
        if (div_cnt >= clk_div) begin
          div_cnt <= 16'h0;
          sck <= ~sck;

          if (!sck) begin
            rx_shift <= {rx_shift[6:0], SPI_MISO};
            if (bit_cnt == 3'd0)
              done_fall <= 1'b1;
          end else begin
            if (done_fall) begin
              busy     <= 1'b0;
              done_fall <= 1'b0;
              sck      <= 1'b0;
              rx_data  <= rx_shift;
              rx_valid <= 1'b1;
            end else begin
              bit_cnt  <= bit_cnt - 3'd1;
              tx_shift <= {tx_shift[6:0], 1'b0};
              mosi     <= tx_shift[6];
            end
          end
        end else begin
          div_cnt <= div_cnt + 16'd1;
        end
      end else begin
        sck <= 1'b0;
      end
    end
  end

endmodule
