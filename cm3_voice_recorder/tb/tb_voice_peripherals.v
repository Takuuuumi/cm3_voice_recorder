`timescale 1ns/1ps

module tb_voice_peripherals;
  reg clk;
  reg rst_n;

  reg        psel_i2s;
  reg        psel_adpcm;
  reg        psel_spi;
  reg [11:2] paddr;
  reg        penable;
  reg        pwrite;
  reg [31:0] pwdata;
  wire [31:0] prdata_i2s;
  wire [31:0] prdata_adpcm;
  wire [31:0] prdata_spi;

  reg        mic_sd;
  wire       mic_sck;
  wire       mic_ws;
  wire       i2s_irq;
  wire [4:0] i2s_level;
  wire       i2s_overflow;
  wire       stream_ready;
  wire       stream_valid;
  wire [15:0] stream_sample;

  wire       code_valid;
  wire [3:0] fifo_blocks;
  wire       adpcm_overflow;
  wire       capture_valid;
  wire [7:0] capture_data;
  wire       capture_last;
  wire       spi_sck;
  wire       spi_cs_n;
  wire       spi_mosi;
  wire       spi_miso;
  wire       spi_irq;
  wire       spi_busy;

  reg [7:0]  spi_miso_shift;
  reg [7:0]  capture_mem [0:255];
  integer    capture_count;
  reg [31:0] rdata;
  integer timeout;
  integer idx;

  initial clk = 1'b0;
  always #10 clk = ~clk;

  assign spi_miso = spi_miso_shift[7];

  always @(posedge spi_cs_n or negedge spi_sck) begin
    if (spi_cs_n)
      spi_miso_shift <= 8'hef;
    else
      spi_miso_shift <= {spi_miso_shift[6:0], 1'b0};
  end

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      capture_count <= 0;
    end else if (capture_valid) begin
      if (capture_count < 256)
        capture_mem[capture_count] <= capture_data;
      capture_count <= capture_count + 1;
    end
  end

  apb_i2s_mic U_I2S (
    .PCLK(clk),
    .PRESETn(rst_n),
    .PSEL(psel_i2s),
    .PADDR(paddr),
    .PENABLE(penable),
    .PWRITE(pwrite),
    .PWDATA(pwdata),
    .PRDATA(prdata_i2s),
    .PREADY(),
    .PSLVERR(),
    .MIC_SD(mic_sd),
    .MIC_SCK(mic_sck),
    .MIC_WS(mic_ws),
    .IRQ(i2s_irq),
    .FIFO_LEVEL(i2s_level),
    .OVERFLOW(i2s_overflow),
    .STREAM_READY(stream_ready),
    .STREAM_VALID(stream_valid),
    .STREAM_SAMPLE(stream_sample)
  );

  apb_adpcm_ima #(
    .IMA_SAMPLES_BLOCK(9)
  ) U_ADPCM (
    .PCLK(clk),
    .PRESETn(rst_n),
    .PSEL(psel_adpcm),
    .PADDR(paddr),
    .PENABLE(penable),
    .PWRITE(pwrite),
    .PWDATA(pwdata),
    .PRDATA(prdata_adpcm),
    .PREADY(),
    .PSLVERR(),
    .CODE_VALID(code_valid),
    .STREAM_VALID(stream_valid),
    .STREAM_SAMPLE(stream_sample),
    .STREAM_READY(stream_ready),
    .FIFO_BLOCKS(fifo_blocks),
    .OVERFLOW(adpcm_overflow),
    .CAPTURE_VALID(capture_valid),
    .CAPTURE_DATA(capture_data),
    .CAPTURE_LAST(capture_last),
    .CAPTURE_READY(1'b1)
  );

  apb_spi_flash U_SPI (
    .PCLK(clk),
    .PRESETn(rst_n),
    .PSEL(psel_spi),
    .PADDR(paddr),
    .PENABLE(penable),
    .PWRITE(pwrite),
    .PWDATA(pwdata),
    .PRDATA(prdata_spi),
    .PREADY(),
    .PSLVERR(),
    .SPI_SCK(spi_sck),
    .SPI_CS_N(spi_cs_n),
    .SPI_MOSI(spi_mosi),
    .SPI_MISO(spi_miso),
    .IRQ(spi_irq),
    .BUSY(spi_busy)
  );

  task apb_idle;
    begin
      psel_i2s   = 1'b0;
      psel_adpcm = 1'b0;
      psel_spi   = 1'b0;
      paddr      = 10'h0;
      penable    = 1'b0;
      pwrite     = 1'b0;
      pwdata     = 32'h0;
    end
  endtask

  task apb_write;
    input [1:0] sel;
    input [11:0] addr;
    input [31:0] data;
    begin
      @(posedge clk);
      apb_idle();
      paddr = addr[11:2];
      pwrite = 1'b1;
      pwdata = data;
      case (sel)
        2'd0: psel_i2s = 1'b1;
        2'd1: psel_adpcm = 1'b1;
        default: psel_spi = 1'b1;
      endcase
      @(posedge clk);
      penable = 1'b1;
      @(posedge clk);
      apb_idle();
    end
  endtask

  task apb_read;
    input [1:0] sel;
    input [11:0] addr;
    output [31:0] data;
    begin
      @(posedge clk);
      apb_idle();
      paddr = addr[11:2];
      pwrite = 1'b0;
      case (sel)
        2'd0: psel_i2s = 1'b1;
        2'd1: psel_adpcm = 1'b1;
        default: psel_spi = 1'b1;
      endcase
      @(posedge clk);
      penable = 1'b1;
      #1;
      case (sel)
        2'd0: data = prdata_i2s;
        2'd1: data = prdata_adpcm;
        default: data = prdata_spi;
      endcase
      @(posedge clk);
      apb_idle();
    end
  endtask

  task drive_i2s_left_sample;
    input [23:0] sample;
    integer i;
    begin
      wait (mic_ws == 1'b1);
      wait (mic_ws == 1'b0);
      @(negedge mic_sck);
      for (i = 23; i >= 0; i = i - 1) begin
        mic_sd = sample[i];
        @(negedge mic_sck);
      end
      for (i = 0; i < 8; i = i + 1) begin
        mic_sd = 1'b0;
        @(negedge mic_sck);
      end
    end
  endtask

  initial begin
    $dumpfile("voice_peripherals.vcd");
    $dumpvars(0, tb_voice_peripherals);

    rst_n = 1'b0;
    mic_sd = 1'b0;
    spi_miso_shift = 8'hef;
    capture_count = 0;
    apb_idle();

    repeat (8) @(posedge clk);
    rst_n = 1'b1;
    repeat (4) @(posedge clk);

    apb_write(2'd1, 12'h000, 32'h00000009);
    apb_write(2'd0, 12'h004, 32'd5);
    apb_write(2'd0, 12'h000, 32'h00000001);

    fork
      begin
        for (idx = 0; idx < 9; idx = idx + 1)
          drive_i2s_left_sample(24'h100000);
      end
      begin
        timeout = 0;
        while (!code_valid && timeout < 20000) begin
          timeout = timeout + 1;
          @(posedge clk);
        end
      end
    join

    if (!code_valid) begin
      $display("ADPCM output FIFO did not receive a block");
      $fatal;
    end

    timeout = 0;
    while ((capture_count < 256) && (timeout < 2000)) begin
      timeout = timeout + 1;
      @(posedge clk);
    end

    apb_read(2'd0, 12'h010, rdata);
    if (rdata != 32'd9) begin
      $display("I2S sample count mismatch: %0d", rdata);
      $fatal;
    end

    if (capture_count < 5) begin
      $display("ADPCM stream did not produce enough bytes: %0d", capture_count);
      $fatal;
    end
    if (capture_mem[0] != 8'h00 || capture_mem[1] != 8'h20 ||
        capture_mem[2] != 8'h00 || capture_mem[3] != 8'h00) begin
      $display("ADPCM stream header mismatch: %02x %02x %02x %02x",
               capture_mem[0], capture_mem[1], capture_mem[2], capture_mem[3]);
      $fatal;
    end

    if (i2s_overflow || adpcm_overflow) begin
      $display("Unexpected overflow i2s=%0d adpcm=%0d", i2s_overflow, adpcm_overflow);
      $fatal;
    end

    $display("VOICE_PERIPHERALS_TEST_PASS samples=%0d captured=%0d",
             9, capture_count);
    #100;
    $finish;
  end
endmodule
