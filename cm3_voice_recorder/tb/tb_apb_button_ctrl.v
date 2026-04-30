`timescale 1ns/1ps

module tb_apb_button_ctrl;
  reg         PCLK;
  reg         PRESETn;
  reg         PSEL;
  reg [11:2]  PADDR;
  reg         PENABLE;
  reg         PWRITE;
  reg [31:0]  PWDATA;
  wire [31:0] PRDATA;
  wire        PREADY;
  wire        PSLVERR;
  reg         KEY0_N;

  apb_button_ctrl U_DUT (
    .PCLK(PCLK),
    .PRESETn(PRESETn),
    .PSEL(PSEL),
    .PADDR(PADDR),
    .PENABLE(PENABLE),
    .PWRITE(PWRITE),
    .PWDATA(PWDATA),
    .PRDATA(PRDATA),
    .PREADY(PREADY),
    .PSLVERR(PSLVERR),
    .KEY0_N(KEY0_N)
  );

  initial begin
    PCLK = 1'b0;
    forever #5 PCLK = ~PCLK;
  end

  task apb_read;
    input [11:2] addr;
    output [31:0] data;
    begin
      @(posedge PCLK);
      PSEL <= 1'b1;
      PADDR <= addr;
      PWRITE <= 1'b0;
      PWDATA <= 32'h0;
      PENABLE <= 1'b0;
      @(posedge PCLK);
      PENABLE <= 1'b1;
      @(posedge PCLK);
      data = PRDATA;
      PSEL <= 1'b0;
      PENABLE <= 1'b0;
    end
  endtask

  task apb_write;
    input [11:2] addr;
    input [31:0] data;
    begin
      @(posedge PCLK);
      PSEL <= 1'b1;
      PADDR <= addr;
      PWRITE <= 1'b1;
      PWDATA <= data;
      PENABLE <= 1'b0;
      @(posedge PCLK);
      PENABLE <= 1'b1;
      @(posedge PCLK);
      PSEL <= 1'b0;
      PENABLE <= 1'b0;
      PWRITE <= 1'b0;
    end
  endtask

  task expect_status;
    input [31:0] mask;
    input [31:0] expected;
    reg [31:0] got;
    begin
      apb_read(10'h000, got);
      if ((got & mask) !== expected) begin
        $display("ERROR: status got=0x%08x mask=0x%08x expected=0x%08x",
                 got, mask, expected);
        $fatal;
      end
    end
  endtask

  initial begin
    PRESETn = 1'b0;
    PSEL = 1'b0;
    PADDR = 10'h000;
    PENABLE = 1'b0;
    PWRITE = 1'b0;
    PWDATA = 32'h0;
    KEY0_N = 1'b1;

    repeat (4) @(posedge PCLK);
    PRESETn = 1'b1;
    repeat (4) @(posedge PCLK);

    if (!PREADY || PSLVERR) begin
      $display("ERROR: APB static response invalid");
      $fatal;
    end

    expect_status(32'h3, 32'h0);

    KEY0_N = 1'b0;
    repeat (4) @(posedge PCLK);
    expect_status(32'h3, 32'h3);

    KEY0_N = 1'b1;
    repeat (4) @(posedge PCLK);
    expect_status(32'h3, 32'h2);

    apb_write(10'h001, 32'h1);
    repeat (2) @(posedge PCLK);
    expect_status(32'h3, 32'h0);

    KEY0_N = 1'b0;
    repeat (4) @(posedge PCLK);
    KEY0_N = 1'b1;
    repeat (1) @(posedge PCLK);
    apb_write(10'h001, 32'h1);
    repeat (4) @(posedge PCLK);
    expect_status(32'h3, 32'h0);

    $display("** TB_APB_BUTTON_CTRL PASSED **");
    $finish;
  end
endmodule
