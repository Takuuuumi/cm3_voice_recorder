`timescale 1ns/1ps

module tb_uart_io;
  localparam [31:0] UART_BAUDDIV_230400_AT_12P5M = 32'd54;

  reg         clk;
  reg         rst_n;
  reg         psel;
  reg  [11:2] paddr;
  reg         penable;
  reg         pwrite;
  reg  [31:0] pwdata;
  reg         rxd;
  wire [31:0] prdata;
  wire        txd;
  wire        txen;
  wire        baudtick;
  wire        txint;
  wire        rxint;
  wire        txovrint;
  wire        rxovrint;
  wire        uartint;

  reg  [31:0] rdata;
  reg  [7:0]  tx_byte;
  reg  [7:0]  rx_byte;
  integer     timeout;
  reg  [3:0]  last_tx_state;
  reg         last_tx_full;

  initial clk = 1'b0;
  always #10 clk = ~clk;

  initial begin
    last_tx_state = 4'h0;
    last_tx_full = 1'b0;
  end

  always @(posedge clk) begin
    if (rst_n && ((U_UART.tx_state != last_tx_state) || (U_UART.tx_buf_full != last_tx_full))) begin
      $display("UART trace t=%0t tx_state=%0d tx_full=%0b txd=%0b baud=%0b",
               $time, U_UART.tx_state, U_UART.tx_buf_full, txd, baudtick);
      last_tx_state <= U_UART.tx_state;
      last_tx_full <= U_UART.tx_buf_full;
    end
  end

  cmsdk_apb_uart U_UART (
    .PCLK(clk),
    .PCLKG(clk),
    .PRESETn(rst_n),
    .PSEL(psel),
    .PADDR(paddr),
    .PENABLE(penable),
    .PWRITE(pwrite),
    .PWDATA(pwdata),
    .ECOREVNUM(4'h0),
    .PRDATA(prdata),
    .PREADY(),
    .PSLVERR(),
    .RXD(rxd),
    .TXD(txd),
    .TXEN(txen),
    .BAUDTICK(baudtick),
    .TXINT(txint),
    .RXINT(rxint),
    .TXOVRINT(txovrint),
    .RXOVRINT(rxovrint),
    .UARTINT(uartint)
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

  task wait_baudticks;
    input integer count;
    integer idx;
    begin
      idx = 0;
      while (idx < count) begin
        @(posedge clk);
        if (baudtick)
          idx = idx + 1;
      end
    end
  endtask

  task capture_tx_byte;
    output [7:0] value;
    integer idx;
    begin
      wait (txd == 1'b0);
      wait_baudticks(24);
      for (idx = 0; idx < 8; idx = idx + 1) begin
        value[idx] = txd;
        wait_baudticks(16);
      end
      wait_baudticks(16);
    end
  endtask

  task drive_rx_byte;
    input [7:0] value;
    integer idx;
    begin
      rxd = 1'b1;
      wait_baudticks(8);
      rxd = 1'b0;
      wait_baudticks(16);
      for (idx = 0; idx < 8; idx = idx + 1) begin
        rxd = value[idx];
        wait_baudticks(16);
      end
      rxd = 1'b1;
      wait_baudticks(16);
    end
  endtask

  initial begin
    rst_n = 1'b0;
    rxd = 1'b1;
    apb_idle();
    repeat (8) @(posedge clk);
    rst_n = 1'b1;
    repeat (4) @(posedge clk);

    apb_write(12'h010, UART_BAUDDIV_230400_AT_12P5M);
    apb_write(12'h008, 32'h0000_0003);
    apb_read(12'h010, rdata);
    $display("UART debug bauddiv=%08x", rdata);
    apb_read(12'h008, rdata);
    $display("UART debug ctrl=%08x", rdata);

    apb_write(12'h000, 32'h0000_00A5);
    capture_tx_byte(tx_byte);
    if (tx_byte != 8'hA5) begin
      $display("UART TX mismatch: expected A5 got %02x", tx_byte);
      $fatal;
    end
    apb_read(12'h004, rdata);
    $display("UART debug status_after_tx=%08x", rdata);

    fork
      drive_rx_byte(8'h3C);
    join

    timeout = 0;
    rdata = 32'h0;
    while (((rdata[1:0] & 2'b10) == 2'b00) && (timeout < 2000)) begin
      timeout = timeout + 1;
      apb_read(12'h004, rdata);
    end
    if ((rdata[1:0] & 2'b10) == 2'b00) begin
      $display("UART RX full flag did not assert");
      $fatal;
    end

    apb_read(12'h000, rdata);
    rx_byte = rdata[7:0];
    if (rx_byte != 8'h3C) begin
      $display("UART RX mismatch: expected 3C got %02x", rx_byte);
      $fatal;
    end

    apb_read(12'h004, rdata);
    if ((rdata[1:0] & 2'b10) != 2'b00) begin
      $display("UART RX full flag did not clear after read");
      $fatal;
    end

    $display("UART_IO_TEST_PASS bauddiv=%0d tx=%02x rx=%02x txint=%0b rxint=%0b",
             UART_BAUDDIV_230400_AT_12P5M, tx_byte, rx_byte, txint, rxint);
    #100;
    $finish;
  end

  initial begin
    #200_000;
    $display("UART_IO_TIMEOUT txd=%0b txen=%0b baudtick=%0b tx_state=%0d rx_state=%0d status=%08x txbuf=%02x txfull=%0b we00=%0b",
             txd, txen, baudtick, U_UART.tx_state, U_UART.rx_state, U_UART.uart_status,
             U_UART.reg_tx_buf, U_UART.tx_buf_full, U_UART.write_enable00);
    $fatal;
  end

endmodule
