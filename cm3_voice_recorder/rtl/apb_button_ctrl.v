`timescale 1ns/1ps

module apb_button_ctrl (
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

  input  wire        KEY0_N
);

  reg key0_meta_n;
  reg key0_sync_n;
  reg key0_sync_n_d;
  reg stop_latched;

  wire apb_wr = PSEL & PENABLE & PWRITE;
  wire key0_pressed = ~key0_sync_n;
  wire key0_falling = key0_sync_n_d & ~key0_sync_n;

  assign PREADY  = 1'b1;
  assign PSLVERR = 1'b0;

  always @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      key0_meta_n   <= 1'b1;
      key0_sync_n   <= 1'b1;
      key0_sync_n_d <= 1'b1;
      stop_latched  <= 1'b0;
    end else begin
      key0_meta_n   <= KEY0_N;
      key0_sync_n   <= key0_meta_n;
      key0_sync_n_d <= key0_sync_n;

      if (key0_falling)
        stop_latched <= 1'b1;

      if (apb_wr && (PADDR[5:2] == 4'h1) && PWDATA[0])
        stop_latched <= 1'b0;
    end
  end

  always @(*) begin
    case (PADDR[5:2])
      4'h0: PRDATA = {30'h0, stop_latched, key0_pressed};
      default: PRDATA = 32'h0;
    endcase
  end

endmodule
