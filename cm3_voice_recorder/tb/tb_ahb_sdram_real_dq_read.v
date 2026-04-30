`timescale 1ns/1ps

module tb_ahb_sdram_real_dq_read;
  reg         clk = 1'b0;
  reg         rst_n = 1'b0;
  reg         hsel = 1'b0;
  reg  [1:0]  htrans = 2'b00;
  reg  [31:0] haddr = 32'h0;
  reg         hwrite = 1'b0;
  reg  [2:0]  hsize = 3'b000;
  reg  [31:0] hwdata = 32'h0;
  wire [31:0] hrdata;
  wire        hreadyout;
  wire [1:0]  hresp;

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

  reg  [15:0] dram_drive_data = 16'h5aa5;
  reg         dram_drive_en = 1'b1;

  assign dram_dq = dram_drive_en ? dram_drive_data : 16'hzzzz;

  always #5 clk = ~clk;

  task ahb_read_byte;
    input [31:0] addr;
    output [31:0] data;
    integer timeout;
    begin
      @(posedge clk);
      hsel <= 1'b1;
      htrans <= 2'b10;
      hwrite <= 1'b0;
      hsize <= 3'b000;
      haddr <= addr;
      @(posedge clk);
      hsel <= 1'b0;
      htrans <= 2'b00;

      timeout = 0;
      while (hreadyout && timeout < 1000) begin
        timeout = timeout + 1;
        @(posedge clk);
      end
      if (hreadyout) begin
        $display("AHB read never entered wait state");
        $fatal(1);
      end

      timeout = 0;
      while (!hreadyout && timeout < 1000) begin
        timeout = timeout + 1;
        @(posedge clk);
      end
      if (!hreadyout) begin
        $display("AHB read timed out");
        $fatal(1);
      end
      @(posedge clk);
      data = hrdata;
    end
  endtask

  task ahb_read_word;
    input [31:0] addr;
    output [31:0] data;
    integer timeout;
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

      timeout = 0;
      while (hreadyout && timeout < 1000) begin
        timeout = timeout + 1;
        @(posedge clk);
      end
      if (hreadyout) begin
        $display("AHB word read never entered wait state");
        $fatal(1);
      end

      timeout = 0;
      while (!hreadyout && timeout < 1000) begin
        timeout = timeout + 1;
        @(posedge clk);
      end
      if (!hreadyout) begin
        $display("AHB word read timed out");
        $fatal(1);
      end
      @(posedge clk);
      data = hrdata;
    end
  endtask

  reg [31:0] read_data;

  initial begin
    repeat (8) @(posedge clk);
    rst_n = 1'b1;

    repeat (4000) @(posedge clk);

    ahb_read_byte(32'h2001_0000, read_data);
    if (read_data !== 32'h000000a5) begin
      $display("SDRAM DQ low-byte read mismatch got=%08x expected=000000a5", read_data);
      $fatal(1);
    end

    ahb_read_byte(32'h2001_0001, read_data);
    if (read_data !== 32'h00005a00) begin
      $display("SDRAM DQ high-byte read mismatch got=%08x expected=00005a00", read_data);
      $fatal(1);
    end

    ahb_read_word(32'h2001_0000, read_data);
    if (read_data !== 32'h5aa55aa5) begin
      $display("SDRAM DQ word read mismatch got=%08x expected=5aa55aa5", read_data);
      $fatal(1);
    end

    $display("AHB_SDRAM_REAL_DQ_READ_PASS");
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
