`timescale 1ns/1ps

module tb_busmatrix_sdram_window;
  reg clk = 1'b0;
  reg rst_n = 1'b0;
  reg sel = 1'b1;
  reg [31:10] addr_dec = 22'h0;
  reg [1:0] trans = 2'b10;

  wire [3:0] sel0;
  wire [3:0] sel1;
  wire [3:0] sel2;

  integer errors;

  always #5 clk = ~clk;

  task check_addr;
    input [31:0] addr;
    input expect_mi2;
    begin
      addr_dec = addr[31:10];
      trans = 2'b10;
      #1;
      if ((sel2 !== {4{expect_mi2}}) ||
          (sel0 !== {4{(addr < 32'h0001_0000)}}) ||
          (sel1 !== {4{((addr >= 32'h4000_0000) && (addr <= 32'h7fff_ffff))}})) begin
        $display("BUSMATRIX_DECODE_MISMATCH addr=%08x sel0=%b sel1=%b sel2=%b expect_mi2=%0b",
                 addr, sel0, sel1, sel2, expect_mi2);
        errors = errors + 1;
      end
      @(posedge clk);
    end
  endtask

  initial begin
    repeat (2) @(posedge clk);
    rst_n = 1'b1;
    errors = 0;

    check_addr(32'h2000_ffff, 1'b0);
    check_addr(32'h2001_0000, 1'b1);
    check_addr(32'h2001_0004, 1'b1);
    check_addr(32'h204b_3ffc, 1'b1);
    check_addr(32'h2080_ffff, 1'b1);
    check_addr(32'h2081_0000, 1'b0);
    check_addr(32'h4000_0000, 1'b0);

    if (errors != 0) begin
      $display("BUSMATRIX_SDRAM_WINDOW_FAIL errors=%0d", errors);
      $fatal(1);
    end
    $display("BUSMATRIX_SDRAM_WINDOW_PASS all SI decoders select MI2 for 0x20010000..0x2080ffff");
    $finish;
  end

  cmsdk_ahb_bm_decodeSI0 U_DEC0 (
    .HCLK(clk), .HRESETn(rst_n), .HREADYS(1'b1), .sel_dec(sel),
    .decode_addr_dec(addr_dec), .trans_dec(trans),
    .active_dec0(1'b1), .readyout_dec0(1'b1), .resp_dec0(2'b00), .rdata_dec0(32'h0), .ruser_dec0(32'h0),
    .active_dec1(1'b1), .readyout_dec1(1'b1), .resp_dec1(2'b00), .rdata_dec1(32'h0), .ruser_dec1(32'h0),
    .active_dec2(1'b1), .readyout_dec2(1'b1), .resp_dec2(2'b00), .rdata_dec2(32'h0), .ruser_dec2(32'h0),
    .sel_dec0(sel0[0]), .sel_dec1(sel1[0]), .sel_dec2(sel2[0]),
    .active_dec(), .HREADYOUTS(), .HRESPS(), .HRUSERS(), .HRDATAS()
  );

  cmsdk_ahb_bm_decodeSI1 U_DEC1 (
    .HCLK(clk), .HRESETn(rst_n), .HREADYS(1'b1), .sel_dec(sel),
    .decode_addr_dec(addr_dec), .trans_dec(trans),
    .active_dec0(1'b1), .readyout_dec0(1'b1), .resp_dec0(2'b00), .rdata_dec0(32'h0), .ruser_dec0(32'h0),
    .active_dec1(1'b1), .readyout_dec1(1'b1), .resp_dec1(2'b00), .rdata_dec1(32'h0), .ruser_dec1(32'h0),
    .active_dec2(1'b1), .readyout_dec2(1'b1), .resp_dec2(2'b00), .rdata_dec2(32'h0), .ruser_dec2(32'h0),
    .sel_dec0(sel0[1]), .sel_dec1(sel1[1]), .sel_dec2(sel2[1]),
    .active_dec(), .HREADYOUTS(), .HRESPS(), .HRUSERS(), .HRDATAS()
  );

  cmsdk_ahb_bm_decodeSI2 U_DEC2 (
    .HCLK(clk), .HRESETn(rst_n), .HREADYS(1'b1), .sel_dec(sel),
    .decode_addr_dec(addr_dec), .trans_dec(trans),
    .active_dec0(1'b1), .readyout_dec0(1'b1), .resp_dec0(2'b00), .rdata_dec0(32'h0), .ruser_dec0(32'h0),
    .active_dec1(1'b1), .readyout_dec1(1'b1), .resp_dec1(2'b00), .rdata_dec1(32'h0), .ruser_dec1(32'h0),
    .active_dec2(1'b1), .readyout_dec2(1'b1), .resp_dec2(2'b00), .rdata_dec2(32'h0), .ruser_dec2(32'h0),
    .sel_dec0(sel0[2]), .sel_dec1(sel1[2]), .sel_dec2(sel2[2]),
    .active_dec(), .HREADYOUTS(), .HRESPS(), .HRUSERS(), .HRDATAS()
  );

  cmsdk_ahb_bm_decodeSI3 U_DEC3 (
    .HCLK(clk), .HRESETn(rst_n), .HREADYS(1'b1), .sel_dec(sel),
    .decode_addr_dec(addr_dec), .trans_dec(trans),
    .active_dec0(1'b1), .readyout_dec0(1'b1), .resp_dec0(2'b00), .rdata_dec0(32'h0), .ruser_dec0(32'h0),
    .active_dec1(1'b1), .readyout_dec1(1'b1), .resp_dec1(2'b00), .rdata_dec1(32'h0), .ruser_dec1(32'h0),
    .active_dec2(1'b1), .readyout_dec2(1'b1), .resp_dec2(2'b00), .rdata_dec2(32'h0), .ruser_dec2(32'h0),
    .sel_dec0(sel0[3]), .sel_dec1(sel1[3]), .sel_dec2(sel2[3]),
    .active_dec(), .HREADYOUTS(), .HRESPS(), .HRUSERS(), .HRDATAS()
  );
endmodule
