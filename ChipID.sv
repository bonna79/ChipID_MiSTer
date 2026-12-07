//============================================================================
//
//  ChipID Reader for MiSTer (Cyclone V)
//
//  Reads the 64-bit factory Unique Chip ID of the Cyclone V FPGA through the
//  official Intel/Altera ALTCHIP_ID IP and shows it on screen.
//  No HPS / Linux / network / /dev/mem involvement: the ID is read entirely
//  inside the FPGA fabric.
//
//  Targets: DE10-Nano, MultiSystem 2, SuperStation One (5CSEBA6U23I7)
//  Clock  : 50 MHz (CLK_50M through a 1:1 PLL, required by the sys framework)
//  Video  : 320x240 @ 15.625 kHz / 59.64 Hz, or 31.25 kHz with forced_scandoubler
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 2 of the License, or (at your option)
//  any later version.
//
//============================================================================

module emu
(
	`include "sys/emu_ports.vh"
);

///////// Default values for ports not used in this core /////////

assign ADC_BUS  = 'Z;
assign USER_OUT = '1;
assign {UART_RTS, UART_TXD, UART_DTR} = 0;
assign {SD_SCK, SD_MOSI, SD_CS} = 'Z;
assign {SDRAM_DQ, SDRAM_A, SDRAM_BA, SDRAM_CLK, SDRAM_CKE, SDRAM_DQML, SDRAM_DQMH, SDRAM_nWE, SDRAM_nCAS, SDRAM_nRAS, SDRAM_nCS} = 'Z;
assign {DDRAM_CLK, DDRAM_BURSTCNT, DDRAM_ADDR, DDRAM_DIN, DDRAM_BE, DDRAM_RD, DDRAM_WE} = '0;

assign VGA_SL = 0;
assign VGA_F1 = 0;
assign VGA_SCALER  = 0;
assign VGA_DISABLE = 0;
assign HDMI_FREEZE = 0;
assign HDMI_BLACKOUT = 0;
assign HDMI_BOB_DEINT = 0;

assign AUDIO_S = 0;
assign AUDIO_L = 0;
assign AUDIO_R = 0;
assign AUDIO_MIX = 0;

assign LED_DISK = 0;
assign LED_POWER = 0;
assign BUTTONS = 0;

//////////////////////////////////////////////////////////////////

wire [1:0] ar = status[122:121];

assign VIDEO_ARX = (!ar) ? 12'd4 : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? 12'd3 : 12'd0;

`include "build_id.v"
localparam CONF_STR = {
	"ChipID;;",
	"-;",
	"O[122:121],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"-;",
	"T[1],Re-read Chip ID;",
	"-;",
	"R[0],Reset and close OSD;",
	"v,0;",
	"V,v",`BUILD_DATE
};

localparam [47:0] BUILD_DATE_STR = `BUILD_DATE;

wire         forced_scandoubler;
wire   [1:0] buttons;
wire [127:0] status;

// The MiSTer framework requires CLK_VIDEO to come from a PLL output
// (sys_top clock-select blocks), so the 50 MHz input goes through a 1:1 PLL.
wire clk_sys;
wire pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),
	.locked(pll_locked)
);

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),
	.EXT_BUS(),
	.gamma_bus(),

	.forced_scandoubler(forced_scandoubler),

	.buttons(buttons),
	.status(status),
	.status_menumask(16'd0)
);

wire reset = RESET | status[0] | buttons[1] | ~pll_locked;

///////////////////////   CHIP ID   //////////////////////////////

wire [63:0] chip_id;
wire        data_valid;
wire  [1:0] id_state;
wire [15:0] read_cycles;
wire  [7:0] read_count;

chipid_reader chipid_reader
(
	.clk(clk_sys),
	.reset(reset),
	.reread(status[1]),

	.chip_id(chip_id),
	.data_valid(data_valid),
	.state(id_state),
	.read_cycles(read_cycles),
	.read_count(read_count)
);

///////////////////////   VIDEO   ////////////////////////////////
// Video keeps running during reset so the display never loses sync.

wire       vt_ce, vt_hs, vt_vs, vt_hb, vt_vb;
wire [8:0] vt_x, vt_y;

video_timing video_timing
(
	.clk(clk_sys),
	.scandouble(forced_scandoubler),
	.ce_pix(vt_ce),
	.x(vt_x),
	.y(vt_y),
	.hs(vt_hs),
	.vs(vt_vs),
	.hblank(vt_hb),
	.vblank(vt_vb)
);

wire ce_pix, hs, vs, hblank, vblank;

text_display text_display
(
	.clk(clk_sys),

	.ce_in(vt_ce),
	.x(vt_x),
	.y(vt_y),
	.hs_in(vt_hs),
	.vs_in(vt_vs),
	.hb_in(vt_hb),
	.vb_in(vt_vb),

	.chip_id(chip_id),
	.data_valid(data_valid),
	.state(id_state),
	.read_cycles(read_cycles),
	.read_count(read_count),
	.build_date(BUILD_DATE_STR),

	.ce_pix(ce_pix),
	.r(VGA_R),
	.g(VGA_G),
	.b(VGA_B),
	.hs(hs),
	.vs(vs),
	.hblank(hblank),
	.vblank(vblank)
);

assign CLK_VIDEO = clk_sys;
assign CE_PIXEL  = ce_pix;
assign VGA_HS    = hs;
assign VGA_VS    = vs;
assign VGA_DE    = ~(hblank | vblank);

///////////////////////   LED   //////////////////////////////////
// reading: slow blink, ok: solid, error/blank: fast blink

reg [25:0] led_cnt;
always @(posedge clk_sys) led_cnt <= led_cnt + 1'd1;

assign LED_USER = (id_state == 2'd1) ? 1'b1 :
                  (id_state == 2'd0) ? led_cnt[25] : led_cnt[22];

endmodule
