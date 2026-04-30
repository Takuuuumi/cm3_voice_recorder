`timescale 1ns/1ps

module tb_spi_flash_io;
  reg clk;
  reg rst_n;
  reg        psel;
  reg [11:2] paddr;
  reg        penable;
  reg        pwrite;
  reg [31:0] pwdata;
  wire [31:0] prdata;
  wire        spi_sck;
  wire        spi_cs_n;
  wire        spi_mosi;
  wire        spi_miso;
  wire        spi_busy;

  reg [31:0] rdata;
  integer timeout;
  integer scan_idx;

  initial clk = 1'b0;
  always #10 clk = ~clk;

  apb_spi_flash U_SPI (
    .PCLK(clk),
    .PRESETn(rst_n),
    .PSEL(psel),
    .PADDR(paddr),
    .PENABLE(penable),
    .PWRITE(pwrite),
    .PWDATA(pwdata),
    .PRDATA(prdata),
    .PREADY(),
    .PSLVERR(),
    .SPI_SCK(spi_sck),
    .SPI_CS_N(spi_cs_n),
    .SPI_MOSI(spi_mosi),
    .SPI_MISO(spi_miso),
    .IRQ(),
    .BUSY(spi_busy)
  );

  spi_flash_model U_FLASH (
    .SPI_SCK(spi_sck),
    .SPI_CS_N(spi_cs_n),
    .SPI_MOSI(spi_mosi),
    .SPI_MISO(spi_miso)
  );

  task apb_idle;
    begin
      psel = 1'b0;
      paddr = 10'h0;
      penable = 1'b0;
      pwrite = 1'b0;
      pwdata = 32'h0;
    end
  endtask

  task apb_write;
    input [11:0] addr;
    input [31:0] data;
    begin
      @(posedge clk);
      apb_idle();
      paddr = addr[11:2];
      pwrite = 1'b1;
      pwdata = data;
      psel = 1'b1;
      @(posedge clk);
      penable = 1'b1;
      @(posedge clk);
      apb_idle();
    end
  endtask

  task apb_read;
    input [11:0] addr;
    output [31:0] data;
    begin
      @(posedge clk);
      apb_idle();
      paddr = addr[11:2];
      pwrite = 1'b0;
      psel = 1'b1;
      @(posedge clk);
      penable = 1'b1;
      #1 data = prdata;
      @(posedge clk);
      apb_idle();
    end
  endtask

  task spi_wait_done;
    begin
      timeout = 0;
      while (!spi_busy && timeout < 2000) begin
        timeout = timeout + 1;
        @(posedge clk);
      end
      if (!spi_busy) begin
        $display("SPI transfer never started");
        $fatal;
      end
      while (spi_busy && timeout < 4000) begin
        timeout = timeout + 1;
        @(posedge clk);
      end
      if (spi_busy) begin
        $display("SPI transfer timeout");
        $fatal;
      end
    end
  endtask

  task spi_xfer;
    input [7:0] tx;
    output [7:0] rx;
    begin
      apb_write(12'h00c, {24'h0, tx});
      spi_wait_done();
      apb_read(12'h010, rdata);
      rx = rdata[7:0];
    end
  endtask

  reg [7:0] rx0, rx1, rx2, rx3, rx4, rx5, rx6, rx7, rx8, rx9;
  reg       jedec_ok;
  reg       readback_ok;

  initial begin
    $dumpfile("spi_flash_io.vcd");
    $dumpvars(0, tb_spi_flash_io);

    rst_n = 1'b0;
    apb_idle();
    repeat (8) @(posedge clk);
    rst_n = 1'b1;
    repeat (4) @(posedge clk);

    apb_write(12'h004, 32'd1);
    apb_write(12'h000, 32'h3);

    // Read JEDEC ID via external SPI flash interface.
    apb_write(12'h000, 32'h1);
    spi_xfer(8'h9f, rx0);
    spi_xfer(8'hff, rx1);
    spi_xfer(8'hff, rx2);
    spi_xfer(8'hff, rx3);
    spi_xfer(8'hff, rx4);
    spi_xfer(8'hff, rx5);
    spi_xfer(8'hff, rx6);
    spi_xfer(8'hff, rx7);
    spi_xfer(8'hff, rx8);
    apb_write(12'h000, 32'h3);

    jedec_ok =
      ((rx1 == 8'hef) && (rx2 == 8'h40) && (rx3 == 8'h18)) ||
      ((rx2 == 8'hef) && (rx3 == 8'h40) && (rx4 == 8'h18)) ||
      ((rx3 == 8'hef) && (rx4 == 8'h40) && (rx5 == 8'h18)) ||
      ((rx4 == 8'hef) && (rx5 == 8'h40) && (rx6 == 8'h18)) ||
      ((rx3 == 8'hef) && (rx4 == 8'hef) && (rx5 == 8'h40) &&
       (rx6 == 8'h40) && (rx7 == 8'h18)) ||
      ((rx4 == 8'hef) && (rx5 == 8'hef) && (rx6 == 8'h40) &&
       (rx7 == 8'h40) && (rx8 == 8'h18));
    if (!jedec_ok) begin
      $display("SPI JEDEC read mismatch: %02x %02x %02x %02x %02x %02x %02x %02x",
               rx1, rx2, rx3, rx4, rx5, rx6, rx7, rx8);
      $fatal;
    end

    // Program two bytes at 0x20 and read them back.
    apb_write(12'h000, 32'h1);
    spi_xfer(8'h06, rx0);
    apb_write(12'h000, 32'h3);

    apb_write(12'h000, 32'h1);
    spi_xfer(8'h02, rx0);
    spi_xfer(8'h00, rx1);
    spi_xfer(8'h00, rx2);
    spi_xfer(8'h20, rx3);
    spi_xfer(8'h5a, rx4);
    spi_xfer(8'hc3, rx5);
    apb_write(12'h000, 32'h3);

    if ((U_FLASH.mem[16'h20] != 8'h5a) || (U_FLASH.mem[16'h21] != 8'hc3)) begin
      for (scan_idx = 0; scan_idx < 256; scan_idx = scan_idx + 1) begin
        if ((U_FLASH.mem[scan_idx] == 8'h5a) && (U_FLASH.mem[scan_idx + 1] == 8'hc3))
          $display("SPI debug: found programmed pattern at 0x%02x", scan_idx);
      end
      $display("SPI programmed memory mismatch: %02x %02x",
               U_FLASH.mem[16'h20], U_FLASH.mem[16'h21]);
      $fatal;
    end

    apb_write(12'h000, 32'h1);
    spi_xfer(8'h03, rx0);
    spi_xfer(8'h00, rx1);
    spi_xfer(8'h00, rx2);
    spi_xfer(8'h20, rx3);
    spi_xfer(8'hff, rx4);
    spi_xfer(8'hff, rx5);
    spi_xfer(8'hff, rx6);
    spi_xfer(8'hff, rx7);
    spi_xfer(8'hff, rx8);
    spi_xfer(8'hff, rx9);
    apb_write(12'h000, 32'h3);

    readback_ok =
      ((rx4 == 8'h5a) && (rx5 == 8'hc3)) ||
      ((rx5 == 8'h5a) && (rx6 == 8'hc3)) ||
      ((rx6 == 8'h5a) && (rx7 == 8'hc3)) ||
      ((rx4 == 8'h5a) && (rx5 == 8'h5a) && (rx6 == 8'hc3)) ||
      ((rx5 == 8'h5a) && (rx6 == 8'h5a) && (rx7 == 8'hc3)) ||
      ((rx6 == 8'h5a) && (rx7 == 8'h5a) && (rx8 == 8'hc3)) ||
      ((rx7 == 8'h5a) && (rx8 == 8'h5a) && (rx9 == 8'hc3));
    if (!readback_ok) begin
      $display("SPI readback mismatch: %02x %02x %02x %02x %02x %02x",
               rx4, rx5, rx6, rx7, rx8, rx9);
      $fatal;
    end

    // Verify high 24-bit addresses used by the 10-minute WAV image.
    U_FLASH.mem[24'h4a3000] = 8'h00;
    apb_write(12'h000, 32'h1);
    spi_xfer(8'h06, rx0);
    apb_write(12'h000, 32'h3);

    apb_write(12'h000, 32'h1);
    spi_xfer(8'h20, rx0);
    spi_xfer(8'h4a, rx1);
    spi_xfer(8'h30, rx2);
    spi_xfer(8'h00, rx3);
    apb_write(12'h000, 32'h3);

    if (U_FLASH.mem[24'h4a3000] != 8'hff) begin
      $display("SPI high-sector erase mismatch: %02x", U_FLASH.mem[24'h4a3000]);
      $fatal;
    end

    apb_write(12'h000, 32'h1);
    spi_xfer(8'h06, rx0);
    apb_write(12'h000, 32'h3);

    apb_write(12'h000, 32'h1);
    spi_xfer(8'h02, rx0);
    spi_xfer(8'h4a, rx1);
    spi_xfer(8'h3f, rx2);
    spi_xfer(8'hfc, rx3);
    spi_xfer(8'ha5, rx4);
    spi_xfer(8'h5a, rx5);
    apb_write(12'h000, 32'h3);

    apb_write(12'h000, 32'h1);
    spi_xfer(8'h03, rx0);
    spi_xfer(8'h4a, rx1);
    spi_xfer(8'h3f, rx2);
    spi_xfer(8'hfc, rx3);
    spi_xfer(8'hff, rx4);
    spi_xfer(8'hff, rx5);
    spi_xfer(8'hff, rx6);
    spi_xfer(8'hff, rx7);
    apb_write(12'h000, 32'h3);

    if (!(((rx4 == 8'ha5) && (rx5 == 8'h5a)) ||
          ((rx5 == 8'ha5) && (rx6 == 8'h5a)) ||
          ((rx6 == 8'ha5) && (rx7 == 8'h5a)))) begin
      $display("SPI high-address readback mismatch: %02x %02x %02x %02x",
               rx4, rx5, rx6, rx7);
      $fatal;
    end

    $display("SPI_FLASH_IO_TEST_PASS jedec=%02x/%02x/%02x/%02x/%02x/%02x/%02x/%02x read=%02x/%02x/%02x/%02x/%02x/%02x prog=%02x/%02x",
             rx1, rx2, rx3, rx4, rx5, rx6, rx7, rx8,
             rx4, rx5, rx6, rx7, rx8, rx9,
             U_FLASH.mem[16'h20], U_FLASH.mem[16'h21]);
    #100;
    $finish;
  end

endmodule
