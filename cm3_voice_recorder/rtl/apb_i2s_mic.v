`timescale 1ns/1ps

module apb_i2s_mic (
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

  input  wire        MIC_SD,
  output wire        MIC_SCK,
  output wire        MIC_WS,
  output wire        IRQ,
  output wire [4:0]  FIFO_LEVEL,
  output wire        OVERFLOW,
  input  wire        STREAM_READY,
  output reg         STREAM_VALID,
  output reg  [15:0] STREAM_SAMPLE
);

  reg        enable;
  reg        irq_enable;
  reg        channel_sel;
  reg [15:0] clk_div;
  reg        overflow;
  reg [31:0] sample_count;
  reg [31:0] last_sample;

  reg [15:0] div_cnt;
  reg        bclk;
  reg        ws;
  reg [5:0]  bit_cnt;
  reg [31:0] shift_reg;
  reg [1:0]  sd_sync;

  wire apb_wr = PSEL & PENABLE & PWRITE;

  assign PREADY     = 1'b1;
  assign PSLVERR    = 1'b0;
  assign MIC_SCK    = bclk;
  assign MIC_WS     = ws;
  assign IRQ        = irq_enable & overflow;
  assign FIFO_LEVEL = 5'd0;
  assign OVERFLOW   = overflow;

  always @(*) begin
    case (PADDR[5:2])
      4'h0: PRDATA = {28'h0, 1'b0, channel_sel, irq_enable, enable};
      4'h1: PRDATA = {16'h0, clk_div};
      4'h2: PRDATA = {25'h0, STREAM_READY, channel_sel, enable, overflow, 2'b01};
      4'h3: PRDATA = last_sample;
      4'h4: PRDATA = sample_count;
      4'h5: PRDATA = {31'h0, overflow};
      default: PRDATA = 32'h0;
    endcase
  end

  always @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      enable        <= 1'b0;
      irq_enable    <= 1'b0;
      channel_sel   <= 1'b0;
      clk_div       <= 16'd5;
      overflow      <= 1'b0;
      sample_count  <= 32'h0;
      last_sample   <= 32'h0;
      div_cnt       <= 16'h0;
      bclk          <= 1'b0;
      ws            <= 1'b1;
      bit_cnt       <= 6'h0;
      shift_reg     <= 32'h0;
      sd_sync       <= 2'b00;
      STREAM_VALID  <= 1'b0;
      STREAM_SAMPLE <= 16'h0;
    end else begin
      STREAM_VALID <= 1'b0;
      sd_sync      <= {sd_sync[0], MIC_SD};

      if (apb_wr) begin
        case (PADDR[5:2])
          4'h0: begin
            enable      <= PWDATA[0];
            irq_enable  <= PWDATA[1];
            channel_sel <= PWDATA[2];
            if (PWDATA[3]) begin
              overflow     <= 1'b0;
              sample_count <= 32'h0;
              last_sample  <= 32'h0;
              STREAM_VALID <= 1'b0;
            end
          end
          4'h1: clk_div <= (PWDATA[15:0] == 16'h0) ? 16'd1 : PWDATA[15:0];
          4'h5: overflow <= overflow & ~PWDATA[0];
          default: begin end
        endcase
      end

      if (!enable) begin
        div_cnt   <= 16'h0;
        bclk      <= 1'b0;
        ws        <= 1'b1;
        bit_cnt   <= 6'h0;
        shift_reg <= 32'h0;
      end else if (div_cnt >= clk_div) begin
        div_cnt <= 16'h0;
        bclk    <= ~bclk;

        if (!bclk) begin
          shift_reg <= {shift_reg[30:0], sd_sync[1]};
          if (bit_cnt == 6'd31) begin
            bit_cnt <= 6'h0;
            ws      <= ~ws;

            if (ws == channel_sel) begin
              last_sample <= {{8{shift_reg[29]}}, shift_reg[29:6]};
              if (STREAM_READY) begin
                STREAM_VALID  <= 1'b1;
                STREAM_SAMPLE <= shift_reg[29:14];
                sample_count  <= sample_count + 32'd1;
              end else begin
                overflow <= 1'b1;
              end
            end
          end else begin
            bit_cnt <= bit_cnt + 6'd1;
          end
        end
      end else begin
        div_cnt <= div_cnt + 16'd1;
      end
    end
  end

endmodule
