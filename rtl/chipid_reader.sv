//============================================================================
//  ChipID Reader - ALTCHIP_ID controller
//
//  Wraps the official Intel/Altera Unique Chip ID IP (altchip_id) for
//  Cyclone V, pulses its reset, waits for data_valid with a timeout and
//  latches the 64-bit ID.
//
//  altchip_id behaviour (from the IP source):
//    - reset is asynchronous, active high
//    - after reset release: 1 clk load + 64 clk shift, then data_valid=1
//    - data_valid stays high until the next reset
//    - clkin max 100 MHz (we run at 50 MHz)
//============================================================================

module chipid_reader #(
	parameter [23:0] TIMEOUT = 24'd5_000_000   // 100 ms @ 50 MHz
)(
	input             clk,
	input             reset,          // synchronous, any length
	input             reread,         // level; rising edge starts a new read

	output reg [63:0] chip_id,
	output            data_valid,     // raw data_valid from the IP
	output reg  [1:0] state,          // 0=reading 1=ok 2=error(timeout) 3=ok but blank id
	output reg [15:0] read_cycles,    // clocks from reset release to data_valid (saturating)
	output reg  [7:0] read_count      // completed read attempts since power-up
);

localparam ST_READING = 2'd0;
localparam ST_OK      = 2'd1;
localparam ST_ERROR   = 2'd2;
localparam ST_BLANK   = 2'd3;

initial begin
	chip_id    = 64'd0;
	state      = ST_READING;
	read_count = 8'd0;
	read_cycles= 16'd0;
end

//---------------------------------------------------------------------------
// Official IP
//---------------------------------------------------------------------------
reg         ip_reset = 1'b1;
wire        ip_valid;
wire [63:0] ip_id;

altchip_id #(
	.DEVICE_FAMILY ("Cyclone V"),
	.ID_VALUE      (64'hFFFFFFFFFFFFFFFF),   // simulation only
	.ID_VALUE_STR  ("ffffffffffffffff")       // simulation only
) altchip_id_inst (
	.clkin      (clk),
	.reset      (ip_reset),
	.data_valid (ip_valid),
	.chip_id    (ip_id)
);

assign data_valid = ip_valid;

//---------------------------------------------------------------------------
// Control FSM
//---------------------------------------------------------------------------
localparam F_RESET = 2'd0;
localparam F_WAIT  = 2'd1;
localparam F_LATCH = 2'd2;
localparam F_IDLE  = 2'd3;

reg  [1:0] fsm = F_RESET;
reg  [3:0] rst_cnt = 4'd0;
reg [23:0] cyc = 24'd0;
reg        reread_d = 1'b0;

always @(posedge clk) begin
	reread_d <= reread;

	if (reset || (reread && !reread_d)) begin
		fsm      <= F_RESET;
		rst_cnt  <= 4'd0;
		ip_reset <= 1'b1;
		state    <= ST_READING;
	end
	else begin
		case (fsm)
			// hold IP reset for 16 clocks
			F_RESET: begin
				ip_reset <= 1'b1;
				cyc      <= 24'd0;
				rst_cnt  <= rst_cnt + 1'd1;
				if (&rst_cnt) begin
					ip_reset <= 1'b0;
					fsm      <= F_WAIT;
				end
			end

			// wait for data_valid or timeout
			F_WAIT: begin
				cyc <= cyc + 1'd1;
				if (ip_valid) begin
					read_cycles <= (|cyc[23:16]) ? 16'hFFFF : cyc[15:0];
					fsm         <= F_LATCH;
				end
				else if (cyc == TIMEOUT) begin
					read_cycles <= 16'hFFFF;
					read_count  <= read_count + 1'd1;
					state       <= ST_ERROR;
					fsm         <= F_IDLE;
				end
			end

			// chip_id is stable before data_valid rises; sample one clock later anyway
			F_LATCH: begin
				chip_id    <= ip_id;
				read_count <= read_count + 1'd1;
				state      <= ((&ip_id) || !(|ip_id)) ? ST_BLANK : ST_OK;
				fsm        <= F_IDLE;
			end

			default: ;
		endcase
	end
end

endmodule
