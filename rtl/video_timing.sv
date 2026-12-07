//============================================================================
//  ChipID Reader - video timing (from 50 MHz)
//
//  15 kHz : ce = 50/8 = 6.25 MHz, 400 x 262 -> 15.625 kHz / 59.64 Hz, 320x240
//  31 kHz : ce = 50/4 = 12.5 MHz, 400 x 524 -> 31.25 kHz  / 59.64 Hz, 320x480
//           (each line doubled; used when forced_scandoubler is set in MiSTer.ini)
//============================================================================

module video_timing
(
	input            clk,          // 50 MHz
	input            scandouble,

	output reg       ce_pix,       // aligned with x/y/hs/vs/blank outputs
	output reg [8:0] x,            // 0..399
	output reg [8:0] y,            // logical line 0..261 (halved in 31 kHz mode)
	output reg       hs,
	output reg       vs,
	output reg       hblank,
	output reg       vblank
);

localparam H_ACT = 320, H_FP = 16, H_SYNC = 30, H_TOT = 400;
localparam V_ACT = 240, V_FP = 4,  V_SYNC = 3,  V_TOT = 262;

reg [2:0] div = 3'd0;
reg       dbl = 1'b0;          // mode latched at frame start
reg [9:0] vc  = 10'd0;         // physical line counter
reg [8:0] hc  = 9'd0;          // pixel counter
reg       ce  = 1'b0;          // pixel enable for counters
reg       ce_d = 1'b0;

wire [9:0] v_tot  = dbl ? (V_TOT*2)  : V_TOT;
wire [9:0] v_act  = dbl ? (V_ACT*2)  : V_ACT;
wire [9:0] vs_beg = dbl ? ((V_ACT+V_FP)*2) : (V_ACT+V_FP);
wire [9:0] vs_end = dbl ? ((V_ACT+V_FP+V_SYNC)*2) : (V_ACT+V_FP+V_SYNC);

initial begin
	x = 0; y = 0; hs = 1; vs = 1; hblank = 0; vblank = 0; ce_pix = 0;
end

always @(posedge clk) begin
	div    <= div + 1'd1;
	ce     <= dbl ? (div[1:0] == 2'd3) : (div == 3'd7);

	if (ce) begin
		if (hc == H_TOT-1) begin
			hc <= 9'd0;
			if (vc == v_tot-1) begin
				vc  <= 10'd0;
				dbl <= scandouble;
			end
			else vc <= vc + 1'd1;
		end
		else hc <= hc + 1'd1;
	end

	// Registered outputs, 1 clk behind the counters. ce is delayed by 2 so
	// that ce_pix is high exactly in a cycle where the outputs describe the
	// pixel whose counters were loaded on the previous ce.
	ce_d   <= ce;
	ce_pix <= ce_d;
	x      <= hc;
	y      <= dbl ? vc[9:1] : vc[8:0];
	hblank <= (hc >= H_ACT);
	vblank <= (vc >= v_act);
	hs     <= ~((hc >= H_ACT+H_FP) && (hc < H_ACT+H_FP+H_SYNC));
	vs     <= ~((vc >= vs_beg) && (vc < vs_end));
end

endmodule
