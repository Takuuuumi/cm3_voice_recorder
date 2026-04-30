`timescale 1ns/1ps

module ahb_sdram_slave (
  input  wire        HCLK,
  input  wire        HRESETn,
  input  wire        HSEL,
  input  wire        HREADY,
  input  wire [1:0]  HTRANS,
  input  wire [31:0] HADDR,
  input  wire        HWRITE,
  input  wire [2:0]  HSIZE,
  input  wire [31:0] HWDATA,
  output reg  [31:0] HRDATA,
  output wire        HREADYOUT,
  output wire [1:0]  HRESP,

  output wire [12:0] DRAM_ADDR,
  output wire [1:0]  DRAM_BA,
  output wire        DRAM_CAS_N,
  output wire        DRAM_CKE,
  output wire        DRAM_CLK,
  output wire        DRAM_CS_N,
  inout  wire [15:0] DRAM_DQ,
  output wire        DRAM_LDQM,
  output wire        DRAM_RAS_N,
  output wire        DRAM_UDQM,
  output wire        DRAM_WE_N
);

  wire [31:0] sdram_offset = HADDR - 32'h2001_0000;

`ifdef SIMULATION
  localparam integer SIM_MEM_BYTES = 8388608;

  reg [7:0] sim_mem [0:SIM_MEM_BYTES-1];
  integer sim_i;

  wire        ahb_req_sim = HSEL & HREADY & HTRANS[1];
  wire [22:0] sim_addr    = sdram_offset[22:0];

  assign HRESP      = 2'b00;
  assign HREADYOUT  = 1'b1;
  assign DRAM_ADDR  = 13'h0000;
  assign DRAM_BA    = 2'b00;
  assign DRAM_CAS_N = 1'b1;
  assign DRAM_CKE   = 1'b0;
  assign DRAM_CLK   = HCLK;
  assign DRAM_CS_N  = 1'b1;
  assign DRAM_DQ    = 16'hzzzz;
  assign DRAM_LDQM  = 1'b1;
  assign DRAM_RAS_N = 1'b1;
  assign DRAM_UDQM  = 1'b1;
  assign DRAM_WE_N  = 1'b1;

  always @(posedge HCLK or negedge HRESETn) begin
    if (!HRESETn) begin
      HRDATA <= 32'h0000_0000;
      for (sim_i = 0; sim_i < SIM_MEM_BYTES; sim_i = sim_i + 1)
        sim_mem[sim_i] <= 8'h00;
    end else if (ahb_req_sim) begin
      if (HWRITE) begin
        case (HSIZE)
          3'b000: begin
            if (sdram_offset < SIM_MEM_BYTES)
              sim_mem[sim_addr] <= HWDATA[{HADDR[1:0], 3'b000} +: 8];
          end
          3'b001: begin
            if (sdram_offset < SIM_MEM_BYTES)
              sim_mem[sim_addr] <= HWDATA[{HADDR[1], 4'b0000} +: 8];
            if ((sdram_offset + 32'd1) < SIM_MEM_BYTES)
              sim_mem[sim_addr + 23'd1] <= HWDATA[{HADDR[1], 4'b0000} + 8 +: 8];
          end
          default: begin
            if (sdram_offset < SIM_MEM_BYTES)
              sim_mem[sim_addr] <= HWDATA[7:0];
            if ((sdram_offset + 32'd1) < SIM_MEM_BYTES)
              sim_mem[sim_addr + 23'd1] <= HWDATA[15:8];
            if ((sdram_offset + 32'd2) < SIM_MEM_BYTES)
              sim_mem[sim_addr + 23'd2] <= HWDATA[23:16];
            if ((sdram_offset + 32'd3) < SIM_MEM_BYTES)
              sim_mem[sim_addr + 23'd3] <= HWDATA[31:24];
          end
        endcase
      end else begin
        case (HSIZE)
          3'b000: begin
            case (HADDR[1:0])
              2'b00: HRDATA <= {24'h0, sim_mem[sim_addr]};
              2'b01: HRDATA <= {16'h0, sim_mem[sim_addr], 8'h0};
              2'b10: HRDATA <= {8'h0, sim_mem[sim_addr], 16'h0};
              default: HRDATA <= {sim_mem[sim_addr], 24'h0};
            endcase
          end
          3'b001: begin
            if ((sdram_offset + 32'd1) < SIM_MEM_BYTES)
              HRDATA <= {16'h0, sim_mem[sim_addr + 23'd1], sim_mem[sim_addr]};
            else
              HRDATA <= 32'h0000_0000;
          end
          default: begin
            if ((sdram_offset + 32'd3) < SIM_MEM_BYTES)
              HRDATA <= {sim_mem[sim_addr + 23'd3], sim_mem[sim_addr + 23'd2],
                         sim_mem[sim_addr + 23'd1], sim_mem[sim_addr]};
            else
              HRDATA <= 32'h0000_0000;
          end
        endcase
      end
    end
  end

`else
  localparam S_IDLE       = 4'd0;
  localparam S_WDATA      = 4'd1;
  localparam S_WRITE_LO   = 4'd2;
  localparam S_WRITE_HI   = 4'd3;
  localparam S_READ_LO    = 4'd4;
  localparam S_WAIT_LO    = 4'd5;
  localparam S_READ_HI    = 4'd6;
  localparam S_WAIT_HI    = 4'd7;
  localparam S_READ_DONE  = 4'd8;

  reg        cmd_gap;

  reg [3:0]  state;
  reg [24:0] req_addr_word;
  reg [1:0]  req_addr_lsb;
  reg [2:0]  req_size;
  reg [31:0] req_wdata32;
  reg [15:0] read_lo;

  reg        avs_read_r;
  reg        avs_write_r;
  reg [1:0]  avs_byteenable_r;
  reg [24:0] avs_address_r;
  reg [15:0] avs_writedata_r;

  wire [15:0] avs_readdata;
  wire        avs_readdatavalid;
  wire        avs_waitrequest;
  wire        ahb_req = HSEL & HREADY & HTRANS[1];

  assign HRESP = 2'b00;
  assign HREADYOUT = (state == S_IDLE) || (state == S_READ_DONE);
  assign DRAM_CLK = HCLK;

  altera_sdram_tri_controller #(
    .TRISTATE_EN(0),
    .NUM_CHIPSELECTS(1),
    .CNTRL_ADDR_WIDTH(25),
    .SDRAM_BANK_WIDTH(2),
    .SDRAM_ROW_WIDTH(13),
    .SDRAM_COL_WIDTH(10),
    .SDRAM_DATA_WIDTH(16),
    .CAS_LATENCY(2),
    .INIT_REFRESH(2),
    .REFRESH_PERIOD(196),
    .POWERUP_DELAY(1250),
    .T_RFC(2),
    .T_RP(1),
    .T_RCD(1),
    .T_WR(2),
    .MAX_REC_TIME(1)
  ) U_SDRAM_CTRL (
    .clk(HCLK),
    .rst_n(HRESETn),
    .avs_read(avs_read_r),
    .avs_write(avs_write_r),
    .avs_byteenable(avs_byteenable_r),
    .avs_address(avs_address_r),
    .avs_writedata(avs_writedata_r),
    .avs_readdata(avs_readdata),
    .avs_readdatavalid(avs_readdatavalid),
    .avs_waitrequest(avs_waitrequest),
    .tcm_grant(1'b0),
    .tcm_request(),
    .sdram_addr(DRAM_ADDR),
    .sdram_ba(DRAM_BA),
    .sdram_dq(DRAM_DQ),
    .sdram_dq_out(),
    .sdram_dq_in(DRAM_DQ),
    .sdram_dq_oe(),
    .sdram_dqm({DRAM_UDQM, DRAM_LDQM}),
    .sdram_ras_n(DRAM_RAS_N),
    .sdram_cas_n(DRAM_CAS_N),
    .sdram_we_n(DRAM_WE_N),
    .sdram_cs_n(DRAM_CS_N),
    .sdram_cke(DRAM_CKE)
  );

  always @(posedge HCLK or negedge HRESETn) begin
    if (!HRESETn) begin
      state            <= S_IDLE;
      req_addr_word    <= 25'd0;
      req_addr_lsb     <= 2'b00;
      req_size         <= 3'b000;
      req_wdata32      <= 32'h0000_0000;
      read_lo          <= 16'h0000;
      cmd_gap          <= 1'b0;
      avs_read_r       <= 1'b0;
      avs_write_r      <= 1'b0;
      avs_byteenable_r <= 2'b00;
      avs_address_r    <= 25'd0;
      avs_writedata_r  <= 16'h0000;
      HRDATA           <= 32'h0000_0000;
    end else begin
      avs_read_r  <= 1'b0;
      avs_write_r <= 1'b0;

      case (state)
        S_IDLE: begin
          if (ahb_req) begin
            req_addr_word <= sdram_offset[25:1];
            req_addr_lsb  <= HADDR[1:0];
            req_size      <= HSIZE;
            state         <= HWRITE ? S_WDATA : S_READ_LO;
          end
        end

        S_WDATA: begin
          req_wdata32 <= HWDATA;
          state       <= S_WRITE_LO;
        end

        S_WRITE_LO: begin
          if (cmd_gap) begin
            cmd_gap <= 1'b0;
          end else if (!avs_waitrequest) begin
            avs_write_r      <= 1'b1;
            avs_address_r    <= req_addr_word;
            case (req_size)
              3'b000: begin
                if (!req_addr_lsb[0]) begin
                  avs_byteenable_r <= 2'b01;
                  case (req_addr_lsb)
                    2'b00: avs_writedata_r <= {8'h00, req_wdata32[7:0]};
                    2'b10: avs_writedata_r <= {8'h00, req_wdata32[23:16]};
                    default: avs_writedata_r <= {8'h00, req_wdata32[7:0]};
                  endcase
                end else begin
                  avs_byteenable_r <= 2'b10;
                  case (req_addr_lsb)
                    2'b01: avs_writedata_r <= {req_wdata32[15:8], 8'h00};
                    2'b11: avs_writedata_r <= {req_wdata32[31:24], 8'h00};
                    default: avs_writedata_r <= {req_wdata32[15:8], 8'h00};
                  endcase
                end
                state <= S_IDLE;
              end
              3'b001: begin
                avs_byteenable_r <= 2'b11;
                avs_writedata_r  <= req_addr_lsb[1] ? req_wdata32[31:16] : req_wdata32[15:0];
                state <= S_IDLE;
              end
              default: begin
                avs_byteenable_r <= 2'b11;
                avs_writedata_r  <= req_wdata32[15:0];
                cmd_gap <= 1'b1;
                state <= S_WRITE_HI;
              end
            endcase
          end
        end

        S_WRITE_HI: begin
          if (cmd_gap) begin
            cmd_gap <= 1'b0;
          end else if (!avs_waitrequest) begin
            avs_write_r      <= 1'b1;
            avs_byteenable_r <= 2'b11;
            avs_address_r    <= req_addr_word + 25'd1;
            avs_writedata_r  <= req_wdata32[31:16];
            state <= S_IDLE;
          end
        end

        S_READ_LO: begin
          if (!avs_waitrequest) begin
            avs_read_r       <= 1'b1;
            avs_byteenable_r <= 2'b11;
            avs_address_r    <= req_addr_word;
            state            <= S_WAIT_LO;
          end
        end

        S_WAIT_LO: begin
          if (avs_readdatavalid) begin
            read_lo <= avs_readdata;
            case (req_size)
              3'b000: begin
                case (req_addr_lsb)
                  2'b00: HRDATA <= {24'h0, avs_readdata[7:0]};
                  2'b01: HRDATA <= {16'h0, avs_readdata[15:8], 8'h0};
                  2'b10: HRDATA <= {8'h0, avs_readdata[7:0], 16'h0};
                  default: HRDATA <= {avs_readdata[15:8], 24'h0};
                endcase
                state <= S_READ_DONE;
              end
              3'b001: begin
                HRDATA <= req_addr_lsb[1] ? {avs_readdata, 16'h0000} : {16'h0000, avs_readdata};
                state <= S_READ_DONE;
              end
              default: begin
                cmd_gap <= 1'b1;
                state <= S_READ_HI;
              end
            endcase
          end
        end

        S_READ_HI: begin
          if (cmd_gap) begin
            cmd_gap <= 1'b0;
          end else if (!avs_waitrequest) begin
            avs_read_r       <= 1'b1;
            avs_byteenable_r <= 2'b11;
            avs_address_r    <= req_addr_word + 25'd1;
            state            <= S_WAIT_HI;
          end
        end

        S_WAIT_HI: begin
          if (avs_readdatavalid) begin
            HRDATA <= {avs_readdata, read_lo};
            state <= S_READ_DONE;
          end
        end

        S_READ_DONE: begin
          if (ahb_req) begin
            req_addr_word <= sdram_offset[25:1];
            req_addr_lsb  <= HADDR[1:0];
            req_size      <= HSIZE;
            state         <= HWRITE ? S_WDATA : S_READ_LO;
          end else begin
            state <= S_IDLE;
          end
        end

        default: state <= S_IDLE;
      endcase
    end
  end

`endif

endmodule
