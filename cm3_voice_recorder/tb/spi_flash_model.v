`timescale 1ns/1ps

module spi_flash_model #(
  parameter MEM_BYTES = 8388608
) (
  input  wire SPI_SCK,
  input  wire SPI_CS_N,
  input  wire SPI_MOSI,
  output wire SPI_MISO
);

  reg [7:0] mem [0:MEM_BYTES-1];
  reg [7:0] in_shift;
  reg [7:0] out_shift;
  reg [7:0] cmd;
  reg [23:0] addr_reg;
  reg [7:0]  bit_count;
  reg [15:0] byte_count;
  reg        write_enable_latch;
  reg        miso_r;
  reg [7:0]  status_reg;
  integer i;
  integer addr_idx;
  integer sector_base;
  integer full_addr;

  assign SPI_MISO = miso_r;

  initial begin
    for (i = 0; i < MEM_BYTES; i = i + 1)
      mem[i] = 8'hff;
    mem[16] = 8'ha5;
    mem[17] = 8'h5a;
    in_shift = 8'h00;
    out_shift = 8'h00;
    cmd = 8'h00;
    addr_reg = 24'h0;
    bit_count = 8'd0;
    byte_count = 16'd0;
    write_enable_latch = 1'b0;
    miso_r = 1'b0;
    status_reg = 8'h00;
  end

  always @(negedge SPI_CS_N) begin
    in_shift <= 8'h00;
    out_shift <= 8'h00;
    cmd <= 8'h00;
    addr_reg <= 24'h0;
    bit_count <= 8'd0;
    byte_count <= 16'd0;
    miso_r <= 1'b0;
  end

  always @(posedge SPI_CS_N) begin
`ifdef SPI_FLASH_MODEL_DEBUG
    $display("SPI_FLASH_MODEL cs rise cmd=%02x wel=%0b addr=%06x in_shift=%02x bit_count=%0d byte_count=%0d",
             cmd, write_enable_latch, addr_reg, in_shift, bit_count, byte_count);
`endif
    if (cmd == 8'h06)
      write_enable_latch <= 1'b1;
    else if (cmd == 8'h02)
      write_enable_latch <= 1'b0;
    else if (cmd == 8'h20)
      write_enable_latch <= 1'b0;
  end

  always @(posedge SPI_SCK) begin
    if (!SPI_CS_N) begin
      in_shift <= {in_shift[6:0], SPI_MOSI};
      bit_count <= bit_count + 8'd1;

      if (bit_count == 8'd7) begin
        bit_count <= 8'd0;
        byte_count <= byte_count + 16'd1;

        if (byte_count == 16'd0) begin
`ifdef SPI_FLASH_MODEL_DEBUG
          $display("SPI_FLASH_MODEL first_byte=%02x", {in_shift[6:0], SPI_MOSI});
`endif
          cmd <= {in_shift[6:0], SPI_MOSI};
          if ({in_shift[6:0], SPI_MOSI} == 8'h06)
            write_enable_latch <= 1'b1;
          case ({in_shift[6:0], SPI_MOSI})
            8'h05: out_shift <= {status_reg[6:0], status_reg[7]};
            8'h9f: out_shift <= 8'hef;
            default: out_shift <= 8'h00;
          endcase
        end else begin
          case (cmd)
            8'h05: begin
              out_shift <= {status_reg[6:0], status_reg[7]};
            end
            8'h9f: begin
              case (byte_count)
                16'd1: out_shift <= 8'h40;
                16'd2: out_shift <= 8'h18;
                default: out_shift <= 8'h00;
              endcase
            end
            8'h20,
            8'h02,
            8'h03: begin
              if (byte_count < 16'd3) begin
                addr_reg <= {addr_reg[15:0], in_shift[6:0], SPI_MOSI};
              end else if (byte_count == 16'd3) begin
                full_addr = {addr_reg[15:0], in_shift[6:0], SPI_MOSI};
                case (cmd)
                  8'h20: begin
                    if (write_enable_latch) begin
                      sector_base = (full_addr & 24'hfff000);
                      for (i = 0; i < 4096; i = i + 1) begin
                        if ((sector_base + i) < MEM_BYTES)
                          mem[sector_base + i] <= 8'hff;
                      end
                    end
                  end
                  8'h03: begin
                    if (full_addr < MEM_BYTES)
                      out_shift <= mem[full_addr];
                    else
                      out_shift <= 8'hff;
                    addr_reg <= full_addr + 24'd1;
                  end
                  default: begin
                    addr_reg <= full_addr;
                  end
                endcase
              end else begin
                case (cmd)
                  8'h02: begin
                    if (write_enable_latch) begin
                      addr_idx = addr_reg;
`ifdef SPI_FLASH_MODEL_DEBUG
                      $display("SPI_FLASH_MODEL write addr=%06x data=%02x", addr_idx, {in_shift[6:0], SPI_MOSI});
`endif
                      if (addr_idx < MEM_BYTES)
                        mem[addr_idx] <= {in_shift[6:0], SPI_MOSI};
                      addr_reg <= addr_reg + 24'd1;
                    end
                  end
                  8'h03: begin
                    addr_idx = addr_reg;
                    if (addr_idx < MEM_BYTES)
                      out_shift <= mem[addr_idx];
                    else
                      out_shift <= 8'hff;
                    addr_reg <= addr_reg + 24'd1;
                  end
                endcase
              end
            end
            default: begin
              out_shift <= 8'h00;
            end
          endcase
        end
      end
    end
  end

  always @(negedge SPI_SCK or posedge SPI_CS_N) begin
    if (SPI_CS_N) begin
      miso_r <= 1'b0;
    end else begin
      miso_r <= out_shift[7];
      out_shift <= {out_shift[6:0], 1'b0};
    end
  end

endmodule
