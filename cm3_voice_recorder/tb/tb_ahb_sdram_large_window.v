`timescale 1ns/1ps

module tb_ahb_sdram_large_window;
  reg clk = 1'b0;
  reg rst_n = 1'b0;
  reg hsel = 1'b0;
  reg [1:0] htrans = 2'b00;
  reg [31:0] haddr = 32'h0;
  reg hwrite = 1'b0;
  reg [2:0] hsize = 3'b010;
  reg [31:0] hwdata = 32'h0;
  wire [31:0] hrdata;
  wire hreadyout;
  wire [1:0] hresp;

  wire [12:0] dram_addr;
  wire [1:0]  dram_ba;
  wire        dram_cas_n;
  wire        dram_cke;
  wire        dram_clk;
  wire        dram_cs_n;
  tri  [15:0] dram_dq;
  wire        dram_ldqm;
  wire        dram_ras_n;
  wire        dram_udqm;
  wire        dram_we_n;

  integer mismatches;
  reg [31:0] got;

  always #5 clk = ~clk;

  task ahb_write_word;
    input [31:0] addr;
    input [31:0] data;
    begin
      @(posedge clk);
      hsel <= 1'b1;
      htrans <= 2'b10;
      hwrite <= 1'b1;
      hsize <= 3'b010;
      haddr <= addr;
      hwdata <= data;
      @(posedge clk);
      hsel <= 1'b0;
      htrans <= 2'b00;
      hwrite <= 1'b0;
    end
  endtask

  task ahb_read_word;
    input [31:0] addr;
    output [31:0] data;
    begin
      @(posedge clk);
      hsel <= 1'b1;
      htrans <= 2'b10;
      hwrite <= 1'b0;
      hsize <= 3'b010;
      haddr <= addr;
      @(posedge clk);
      hsel <= 1'b0;
      htrans <= 2'b00;
      @(posedge clk);
      #1 data = hrdata;
    end
  endtask

  task check_word;
    input [31:0] addr;
    input [31:0] data;
    begin
      ahb_write_word(addr, data);
      ahb_read_word(addr, got);
      if (got !== data) begin
        $display("LARGE_WINDOW_MISMATCH addr=%08x got=%08x exp=%08x", addr, got, data);
        mismatches = mismatches + 1;
      end
    end
  endtask

  initial begin
    repeat (4) @(posedge clk);
    rst_n = 1'b1;
    repeat (4) @(posedge clk);

    mismatches = 0;
    check_word(32'h2001_0000, 32'h1122_3344);
    check_word(32'h2001_FFFC, 32'h5566_7788);
    check_word(32'h2002_0000, 32'h99aa_bbcc);
    check_word(32'h2010_FFFC, 32'hddee_ff00);
    check_word(32'h204B_3FFC, 32'h1357_9bdf);
    check_word(32'h2080_FFFC, 32'h2468_ace0);

    if (mismatches != 0) begin
      $display("AHB_SDRAM_LARGE_WINDOW_FAIL mismatches=%0d", mismatches);
      $fatal(1);
    end

    $display("AHB_SDRAM_LARGE_WINDOW_PASS checked 0x20010000..0x2080ffff");
    $finish;
  end

  ahb_sdram_slave U_SDRAM (
    .HCLK(clk),
    .HRESETn(rst_n),
    .HSEL(hsel),
    .HREADY(1'b1),
    .HTRANS(htrans),
    .HADDR(haddr),
    .HWRITE(hwrite),
    .HSIZE(hsize),
    .HWDATA(hwdata),
    .HRDATA(hrdata),
    .HREADYOUT(hreadyout),
    .HRESP(hresp),
    .DRAM_ADDR(dram_addr),
    .DRAM_BA(dram_ba),
    .DRAM_CAS_N(dram_cas_n),
    .DRAM_CKE(dram_cke),
    .DRAM_CLK(dram_clk),
    .DRAM_CS_N(dram_cs_n),
    .DRAM_DQ(dram_dq),
    .DRAM_LDQM(dram_ldqm),
    .DRAM_RAS_N(dram_ras_n),
    .DRAM_UDQM(dram_udqm),
    .DRAM_WE_N(dram_we_n)
  );
endmodule
