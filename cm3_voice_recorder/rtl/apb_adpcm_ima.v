`timescale 1ns/1ps

module apb_adpcm_ima #(
  parameter IMA_BLOCK_ALIGN   = 256,
  parameter IMA_SAMPLES_BLOCK = 505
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
  output wire        CODE_VALID,
  input  wire        STREAM_VALID,
  input  wire [15:0] STREAM_SAMPLE,
  output wire        STREAM_READY,
  output wire [3:0]  FIFO_BLOCKS,
  output wire        OVERFLOW,
  output wire        CAPTURE_VALID,
  output wire [7:0]  CAPTURE_DATA,
  output wire        CAPTURE_LAST,
  input  wire        CAPTURE_READY
);

  reg               enable;
  reg               irq_enable;
  reg               overflow;
  reg signed [15:0] predictor;
  reg [6:0]         index;
  reg               block_active;
  reg               have_pending_nibble;
  reg [3:0]         pending_nibble;
  reg [15:0]        block_samples;
  reg [8:0]         block_pos;
  reg [31:0]        total_samples;
  reg [15:0]        total_blocks;

  reg [7:0]         block_mem [0:IMA_BLOCK_ALIGN-1];
  reg               capture_active;
  reg               capture_holdoff;
  reg               capture_done_pending;
  reg [8:0]         capture_idx;

  integer i;
  integer slot;
  integer pos;
  integer step;
  integer diff;
  integer vpdiff;
  integer pred_next;
  integer idx_next;
  reg [3:0] nibble;

  wire apb_wr = PSEL & PENABLE & PWRITE;

  assign PREADY      = 1'b1;
  assign PSLVERR     = 1'b0;
  assign CODE_VALID  = capture_active;
  assign STREAM_READY = enable & ~capture_active;
  assign FIFO_BLOCKS = 4'h0;
  assign OVERFLOW    = overflow;
  assign CAPTURE_VALID = capture_active;
  assign CAPTURE_DATA  = block_mem[capture_idx];
  assign CAPTURE_LAST  = capture_active & (capture_idx == (IMA_BLOCK_ALIGN - 1));

  function integer step_lookup;
    input [6:0] idx;
    begin
      case (idx)
        7'd0: step_lookup = 7;       7'd1: step_lookup = 8;
        7'd2: step_lookup = 9;       7'd3: step_lookup = 10;
        7'd4: step_lookup = 11;      7'd5: step_lookup = 12;
        7'd6: step_lookup = 13;      7'd7: step_lookup = 14;
        7'd8: step_lookup = 16;      7'd9: step_lookup = 17;
        7'd10: step_lookup = 19;     7'd11: step_lookup = 21;
        7'd12: step_lookup = 23;     7'd13: step_lookup = 25;
        7'd14: step_lookup = 28;     7'd15: step_lookup = 31;
        7'd16: step_lookup = 34;     7'd17: step_lookup = 37;
        7'd18: step_lookup = 41;     7'd19: step_lookup = 45;
        7'd20: step_lookup = 50;     7'd21: step_lookup = 55;
        7'd22: step_lookup = 60;     7'd23: step_lookup = 66;
        7'd24: step_lookup = 73;     7'd25: step_lookup = 80;
        7'd26: step_lookup = 88;     7'd27: step_lookup = 97;
        7'd28: step_lookup = 107;    7'd29: step_lookup = 118;
        7'd30: step_lookup = 130;    7'd31: step_lookup = 143;
        7'd32: step_lookup = 157;    7'd33: step_lookup = 173;
        7'd34: step_lookup = 190;    7'd35: step_lookup = 209;
        7'd36: step_lookup = 230;    7'd37: step_lookup = 253;
        7'd38: step_lookup = 279;    7'd39: step_lookup = 307;
        7'd40: step_lookup = 337;    7'd41: step_lookup = 371;
        7'd42: step_lookup = 408;    7'd43: step_lookup = 449;
        7'd44: step_lookup = 494;    7'd45: step_lookup = 544;
        7'd46: step_lookup = 598;    7'd47: step_lookup = 658;
        7'd48: step_lookup = 724;    7'd49: step_lookup = 796;
        7'd50: step_lookup = 876;    7'd51: step_lookup = 963;
        7'd52: step_lookup = 1060;   7'd53: step_lookup = 1166;
        7'd54: step_lookup = 1282;   7'd55: step_lookup = 1411;
        7'd56: step_lookup = 1552;   7'd57: step_lookup = 1707;
        7'd58: step_lookup = 1878;   7'd59: step_lookup = 2066;
        7'd60: step_lookup = 2272;   7'd61: step_lookup = 2499;
        7'd62: step_lookup = 2749;   7'd63: step_lookup = 3024;
        7'd64: step_lookup = 3327;   7'd65: step_lookup = 3660;
        7'd66: step_lookup = 4026;   7'd67: step_lookup = 4428;
        7'd68: step_lookup = 4871;   7'd69: step_lookup = 5358;
        7'd70: step_lookup = 5894;   7'd71: step_lookup = 6484;
        7'd72: step_lookup = 7132;   7'd73: step_lookup = 7845;
        7'd74: step_lookup = 8630;   7'd75: step_lookup = 9493;
        7'd76: step_lookup = 10442;  7'd77: step_lookup = 11487;
        7'd78: step_lookup = 12635;  7'd79: step_lookup = 13899;
        7'd80: step_lookup = 15289;  7'd81: step_lookup = 16818;
        7'd82: step_lookup = 18500;  7'd83: step_lookup = 20350;
        7'd84: step_lookup = 22385;  7'd85: step_lookup = 24623;
        7'd86: step_lookup = 27086;  7'd87: step_lookup = 29794;
        default: step_lookup = 32767;
      endcase
    end
  endfunction

  function integer index_delta;
    input [2:0] nibble_i;
    begin
      case (nibble_i)
        3'd0: index_delta = -1;
        3'd1: index_delta = -1;
        3'd2: index_delta = -1;
        3'd3: index_delta = -1;
        3'd4: index_delta = 2;
        3'd5: index_delta = 4;
        3'd6: index_delta = 6;
        default: index_delta = 8;
      endcase
    end
  endfunction

  task clear_block_state;
    begin
      predictor           = 16'sd0;
      index               = 7'd0;
      block_active        = 1'b0;
      have_pending_nibble = 1'b0;
      pending_nibble      = 4'h0;
      block_samples       = 16'd0;
      block_pos           = 9'd0;
      capture_active      = 1'b0;
      capture_holdoff     = 1'b0;
      capture_done_pending = 1'b0;
      capture_idx         = 9'd0;
      for (i = 0; i < IMA_BLOCK_ALIGN; i = i + 1)
        block_mem[i] = 8'h00;
    end
  endtask

  task clear_stats;
    begin
      total_samples  = 32'd0;
      total_blocks   = 16'd0;
    end
  endtask

  task start_block;
    input signed [15:0] first_sample;
    begin
      predictor           = first_sample;
      block_active        = 1'b1;
      have_pending_nibble = 1'b0;
      pending_nibble      = 4'h0;
      block_samples       = 16'd1;
      block_pos           = 9'd4;
      block_mem[0]        = first_sample[7:0];
      block_mem[1]        = first_sample[15:8];
      block_mem[2]        = {1'b0, index};
      block_mem[3]        = 8'h00;
      for (i = 4; i < IMA_BLOCK_ALIGN; i = i + 1)
        block_mem[i] = 8'h00;
    end
  endtask

  task encode_sample;
    input signed [15:0] pcm;
    begin
      step = step_lookup(index);
      diff = pcm - predictor;
      nibble = 4'h0;
      if (diff < 0) begin
        nibble[3] = 1'b1;
        diff = -diff;
      end

      vpdiff = step >>> 3;
      if (diff >= step) begin
        nibble[2] = 1'b1;
        diff = diff - step;
        vpdiff = vpdiff + step;
      end
      if (diff >= (step >>> 1)) begin
        nibble[1] = 1'b1;
        diff = diff - (step >>> 1);
        vpdiff = vpdiff + (step >>> 1);
      end
      if (diff >= (step >>> 2)) begin
        nibble[0] = 1'b1;
        vpdiff = vpdiff + (step >>> 2);
      end

      pred_next = predictor;
      if (nibble[3])
        pred_next = pred_next - vpdiff;
      else
        pred_next = pred_next + vpdiff;

      if (pred_next > 32767)
        pred_next = 32767;
      else if (pred_next < -32768)
        pred_next = -32768;

      idx_next = index + index_delta(nibble[2:0]);
      if (idx_next < 0)
        idx_next = 0;
      else if (idx_next > 88)
        idx_next = 88;

      predictor = pred_next[15:0];
      index     = idx_next[6:0];

      if (!have_pending_nibble) begin
        pending_nibble      = nibble;
        have_pending_nibble = 1'b1;
      end else if (block_pos < IMA_BLOCK_ALIGN) begin
        block_mem[block_pos] = pending_nibble | (nibble << 4);
        block_pos            = block_pos + 9'd1;
        have_pending_nibble  = 1'b0;
      end
      block_samples = block_samples + 16'd1;
    end
  endtask

  task finalize_block;
    begin
      if (block_active && (block_samples != 16'd0)) begin
        pos = block_pos;
        if (have_pending_nibble && (pos < IMA_BLOCK_ALIGN)) begin
          block_mem[pos] = {4'h0, pending_nibble};
          pos = pos + 1;
        end
        for (i = 0; i < IMA_BLOCK_ALIGN; i = i + 1) begin
          if (i >= pos)
            block_mem[i] = 8'h00;
        end

        have_pending_nibble = 1'b0;
        pending_nibble      = 4'h0;
        block_pos           = IMA_BLOCK_ALIGN[8:0];
        total_blocks        = total_blocks + 16'd1;
        capture_active      = 1'b1;
        capture_holdoff     = 1'b1;
        capture_done_pending = 1'b0;
        capture_idx         = 9'd0;
        block_active        = 1'b0;
        block_samples       = 16'd0;
      end
    end
  endtask

  always @(*) begin
    case (PADDR[5:2])
      4'h0: PRDATA = {24'h0,
                      irq_enable, STREAM_READY, overflow, block_active,
                      CAPTURE_VALID, CODE_VALID, enable};
      4'h1: PRDATA = total_samples;
      4'h2: PRDATA = {16'h0, total_blocks};
      4'h3: PRDATA = 32'h0;
      4'h4: PRDATA = 32'h0;
      4'h5: PRDATA = {16'h0, block_samples};
      default: PRDATA = 32'h0;
    endcase
  end

  always @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      enable      = 1'b0;
      irq_enable  = 1'b0;
      overflow    = 1'b0;
      clear_block_state;
      clear_stats;
    end else begin
      if (apb_wr) begin
        enable     = PWDATA[0];
        irq_enable = PWDATA[1];

        if (PWDATA[3]) begin
          clear_block_state;
          clear_stats;
        end
        if (PWDATA[4])
          overflow = 1'b0;
        if (PWDATA[2])
          finalize_block;
      end

      if (STREAM_VALID && STREAM_READY) begin
        if (!block_active) begin
          start_block(STREAM_SAMPLE);
          total_samples = total_samples + 32'd1;
        end else begin
          encode_sample(STREAM_SAMPLE);
          total_samples = total_samples + 32'd1;
          if (block_samples == IMA_SAMPLES_BLOCK[15:0])
            finalize_block;
        end
      end

      if (capture_active) begin
        if (capture_holdoff)
          capture_holdoff = 1'b0;
        else if (capture_done_pending) begin
          capture_active = 1'b0;
          capture_done_pending = 1'b0;
        end
        else if (CAPTURE_READY) begin
          if (capture_idx == (IMA_BLOCK_ALIGN - 1))
            capture_done_pending = 1'b1;
          else
            capture_idx = capture_idx + 9'd1;
        end
      end
    end
  end

endmodule
