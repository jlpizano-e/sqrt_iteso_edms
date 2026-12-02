/*
 * Copyright (c) 2024 Your Name
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_sqrt_iteso_edms (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  // All output pins must be assigned. If not used, assign to 0.
wire ready_wire;

assign uio_oe = 8'b10000000;
assign uio_out[6:0] = 7'b0000000;
assign uio_out[7]   = ready_wire;
 

SQRT
#(
	.WORD_LENGTH( 16)
)
SQRT_ITESO
(
	// Input Ports
  .clk(clk),
	.reset(rst_n),
	.start_i(uio_in[6]),
	.radicand_i({uio_in[5:0], ui_in}),

	// Output Ports
	.ready_o(ready_wire),
	.square_root_o(uo_out)
);


  // List all unused inputs to prevent warnings
  wire _unused = &{ena, uio_in[7], 1'b0};
  

endmodule



 module SQRT
#(
	parameter WORD_LENGTH = 16
)
(
	// Input Ports
	input clk,
	input reset,
	input start_i,
	input [13:0] radicand_i,

	// Output Ports
	output ready_o,
	output [WORD_LENGTH/2-1:0] square_root_o
);


wire [WORD_LENGTH+1:0] remainder;
wire [WORD_LENGTH-1:0] partial_sqrt;
wire [WORD_LENGTH+1:0] result_from_adder;

wire load_iterations_wire;
wire load_radicand_wire;
wire shift_radicand_wire;
wire sync_reset_wire;
wire shift_partial_sqrt_wire;
wire load_remainder_wire;
wire msb_of_radicand;
wire msb_1_of_radicand;
wire sqrt_bit;
wire not_remainder;
wire sqrt_register_wire;
wire start_trigger_wire;



sqrt_trigger
SQRT_TRIGGER_START
(
	// Input Ports
	.clk(clk),
	.reset(reset),
	.signal_i(start_i),

	// Output Ports
	.trigger_o(start_trigger_wire)
);


/*****************************************************************************************/
SQRT_Control

CONTROL
(
	// Input Ports
	.clk(clk),
	.reset(reset),
	.start_i(start_trigger_wire),
	// Output Ports
	.load_radicand_o(load_radicand_wire),
	.shift_radicand_o(shift_radicand_wire),
	.sync_reset_o(sync_reset_wire),
	.shift_partial_sqrt_o(shift_partial_sqrt_wire),
	.load_remainder_o(load_remainder_wire),
	.sqrt_register_o(sqrt_register_wire),
	.ready_o(ready_o)
);


/*****************************************************************************************/

SQRT_Shift_Register_PI_SO

#(
	// Parameter Declarations
	.WORD_LENGTH(WORD_LENGTH)
)
Input_Register_For_Radicand
(
	// Input Ports
	.clk(clk),
	.reset(reset),
	.load_i(load_radicand_wire),
	.shift_i(shift_radicand_wire),
	.parallel_input_i(radicand_i),

	// Output Ports
	.serial_output_1_o(msb_of_radicand),
	.serial_output_2_o(msb_1_of_radicand)

);


assign sqrt_bit = ~result_from_adder[WORD_LENGTH+1];

SQRT_Shift_Register_SI_PO
#(
	.WORD_LENGTH(WORD_LENGTH)
)
Shift_Register_For_Partial_SQRT
(
	// Input Ports
	.clk(clk),
	.reset(reset),
	.sync_reset_i(sync_reset_wire),
	.shift_i(shift_partial_sqrt_wire),
	.serial_input_i(sqrt_bit),

	// Output Ports
	.parallel_output_o(partial_sqrt)
);




assign not_remainder =~ remainder[WORD_LENGTH+1];

Adder_Sub
#(
 .WORD_LENGTH(WORD_LENGTH+2)
)
Adder_Substractor
(
	.addsub_ctrl_i(not_remainder),
	.a_i({remainder[WORD_LENGTH-1:0], msb_of_radicand, msb_1_of_radicand}),
	.b_i({partial_sqrt,remainder[WORD_LENGTH+1],1'b1}),
	.c_o(result_from_adder)
	
);


SQRT_Register_SyncR
#(
	.WORD_LENGTH(WORD_LENGTH+2)
)
Register_For_The_remainder
(
	// Input Ports
	.clk(clk),
	.reset(reset),
	.sync_reset_i(sync_reset_wire),
	.load_i(load_remainder_wire),
	.parallel_input_i(result_from_adder),

	// Output Ports
	.parallel_output_o(remainder)
);



register
#(
    .WORD_LENGTH(WORD_LENGTH/2)
)
SQRT_REGISTER
(
    .clk(clk),
    .reset(reset),
    .enable(sqrt_register_wire),
    .data_input_i(partial_sqrt[7:0]),

    .data_output_o(square_root_o)
);


endmodule

 


module Adder_Sub 
#(
  // Parameter Declarations
  parameter WORD_LENGTH = 8
)
(
  input wire [WORD_LENGTH-1:0]a_i,
  input wire [WORD_LENGTH-1:0]b_i,
  input wire addsub_ctrl_i,
  output wire [WORD_LENGTH-1:0]c_o
  );

wire [WORD_LENGTH-1:0]b_aux;

// XOR
assign b_aux = b_i ^ {WORD_LENGTH{addsub_ctrl_i}};

// Sumador
assign c_o = a_i + b_aux + addsub_ctrl_i;

endmodule

module register
#(
    parameter WORD_LENGTH = 32
)
(
    input wire clk,
    input wire reset,
    input wire enable,
    input wire [WORD_LENGTH - 1:0] data_input_i,

    output reg [WORD_LENGTH - 1:0] data_output_o
);



always @(negedge reset or posedge clk) begin
    if (reset == 1'b0)
        data_output_o <= 0;
    else
        if (enable == 1'b1)
            data_output_o <= data_input_i;
end

endmodule


module Shifth_Register_left
#(
    // Parameter Declarations
    parameter WORD_LENGTH = 8
)
(
    // Input Ports
    input wire clk,
    input wire reset,
    input wire load_i,
    input wire shift_i,
    input wire [WORD_LENGTH-1:0] parallel_input_i,

    // Output Ports
    output wire serial_output_o
);

    // Internal Register
    reg [WORD_LENGTH-1:0] shift_register;

    // Sequential Logic
    always @(posedge clk or negedge reset ) begin
        if (reset == 1'b0)
            shift_register <= {WORD_LENGTH{1'b0}};
        else if (load_i)
            shift_register <= parallel_input_i;
        else if (shift_i)
            shift_register <= shift_register << 1;
    end

    // Serial Output
    assign serial_output_o = shift_register[WORD_LENGTH-1];

endmodule





 module SQRT_Control
(
	// Input Ports
	input wire clk,
	input wire reset,
	input wire start_i,

	// Output Ports
	output wire load_radicand_o,
	output wire shift_radicand_o,
	output wire sync_reset_o,
	output wire shift_partial_sqrt_o,
	output wire load_remainder_o,
	output wire sqrt_register_o,
	output wire ready_o
);


wire max_value_of_counter_wire;
wire enable_counter_wire;
wire load_iterations_wire;



SQRT_State_Machine
State_Machine
(
	// Input Ports
	.clk(clk),
	.reset(reset),
	.start_i(start_i),
	.max_value_of_counter_i(max_value_of_counter_wire),

	// Output Ports
	.load_radicand_o(load_radicand_o),
	.shift_radicand_o(shift_radicand_o),
	.sync_reset_o(sync_reset_o),
	.shift_partial_sqrt_o(shift_partial_sqrt_o),
	.sqrt_register_o(sqrt_register_o),
	.load_remainder_o(load_remainder_o),
	.ready_o(ready_o),
	.enable_counter_o(enable_counter_wire)
);

SQRT_Counter

Counter
(
	// Input Ports
	.clk(clk),
	.reset(reset),
	.enable_i(enable_counter_wire),


	// Output Ports
	.max_value_o(max_value_of_counter_wire)
);


endmodule

 


module SQRT_Counter

(
	// Input Ports
	input wire clk,/*Main Clock*/
	input wire reset,enable_i,/*reset and enable*/

	// Output Ports
//	output[NBITS-1:0] CountOut,/*Puerto de salida*/
	output wire max_value_o
);

reg max;
reg[2:0] count;

	always @ (posedge clk or negedge reset)
	begin
		if (reset==1'b0)
			count <= 3'h0;
		else begin
		if(enable_i==1)begin
			if(count == 3'h7)
				count <= 0;
			else
				count <= count + 1'b1;
		end
		end
	end

//--------------------------------------------------------------------------------------------

always@(count)
begin
	    if (count== 3'h7)
			max = 1'b1;
		else 
			max = 1'b0;
end
//----------------------------------------------------------------------------------------------
assign max_value_o=max;

endmodule



 module SQRT_Register_SyncR
#(
	parameter WORD_LENGTH =8
)

(
	// Input Ports
	input wire clk,
	input wire reset,
	input wire sync_reset_i,
	input wire load_i,
	input wire [WORD_LENGTH-1:0] parallel_input_i,


	// Output Ports
	output wire [WORD_LENGTH-1:0] parallel_output_o
);


reg  [WORD_LENGTH-1:0] data;

always@(posedge clk or negedge reset) begin
	if(reset==0) begin
		data <= {WORD_LENGTH{1'b0}};
	end
	else 

		if(load_i==1) begin
			if(sync_reset_i==1)
				data <= {WORD_LENGTH{1'b0}};
			else
				data <= parallel_input_i;
		end
end//always


assign parallel_output_o = data;

endmodule

 


module SQRT_Shift_Register_PI_SO

#(
	// Parameter Declarations
	parameter WORD_LENGTH = 16 // Fixed bit mapping requires WORD_LENGTH = 16
)

(
	// Input Ports
	input wire clk,
	input wire reset,
	input wire load_i,
	input wire shift_i,
	input wire [WORD_LENGTH-1:0]parallel_input_i,

	// Output Ports
	output wire serial_output_1_o,
	output wire serial_output_2_o
	//output Output_2
);

// Internal Signals
wire [(WORD_LENGTH/2)-1:0] inputs_for_sr_1;
wire [(WORD_LENGTH/2)-1:0] inputs_for_sr_2;

// Continuous Assignments (WORD_LENGTH = 16)
assign inputs_for_sr_1 = {parallel_input_i[15], parallel_input_i[13],
                          parallel_input_i[11], parallel_input_i[9],
                          parallel_input_i[7],  parallel_input_i[5],
                          parallel_input_i[3],  parallel_input_i[1]};
assign inputs_for_sr_2 = {parallel_input_i[14], parallel_input_i[12],
                          parallel_input_i[10], parallel_input_i[8],
                          parallel_input_i[6],  parallel_input_i[4],
                          parallel_input_i[2],  parallel_input_i[0]};

/***********************************************************************/
Shifth_Register_left

#(
	// Parameter Declarations
	.WORD_LENGTH(WORD_LENGTH/2)
)
Shift_Register_1
(
	// Input Ports
	.clk(clk),
	.reset(reset),
	.load_i(load_i),
	.shift_i(shift_i),
	.parallel_input_i(inputs_for_sr_1),

	// Output Ports
	.serial_output_o(serial_output_1_o)
);
/***********************************************************************/
Shifth_Register_left

#(
	// Parameter Declarations
	.WORD_LENGTH(WORD_LENGTH/2)
)
Shift_Register_2
(
	// Input Ports
	.clk(clk),
	.reset(reset),
	.load_i(load_i),
	.shift_i(shift_i),
	.parallel_input_i(inputs_for_sr_2),

	// Output Ports
	.serial_output_o(serial_output_2_o)
);

endmodule



module SQRT_Shift_Register_SI_PO
#(parameter WORD_LENGTH = 16)
(
	// Input Ports
	input clk,
	input reset,
	input sync_reset_i,
	input shift_i,
	input serial_input_i,

	// Output Ports
	output reg [WORD_LENGTH-1:0] parallel_output_o
);

	always @ (posedge clk or negedge reset)
      if (reset==0)
         parallel_output_o <= 0;
	  else if (sync_reset_i)
    	parallel_output_o <= 0;
      else begin
         if (shift_i)
           parallel_output_o <= {parallel_output_o[WORD_LENGTH-2:0], serial_input_i};    // Corrimiento a la izquierda
         else
            parallel_output_o <= parallel_output_o;                         
      end
	  
endmodule


module SQRT_State_Machine(
  input wire clk,
  input wire reset,
  input wire start_i,
  input wire max_value_of_counter_i,

  output reg load_radicand_o,
  output reg shift_radicand_o,
  output reg sync_reset_o,
  output reg shift_partial_sqrt_o,
  output reg load_remainder_o,
  output reg sqrt_register_o,
  output reg ready_o,
  output reg enable_counter_o
);

  localparam [3:0]
    INITIAL_STATE           = 4'b0000, 
    LOADING_RADICAND_STATE  = 4'b0010, 
    SYNC_RST_STATE          = 4'b0001,
    ENABLING_COUNTER_STATE  = 4'b0011,
    LOAD_SQRT_STATE         = 4'b0100;
  
  reg [3:0]current_state;
  reg [3:0]next_state;

// State register
always @(posedge clk or negedge reset) begin
  if (!reset)
    current_state <= INITIAL_STATE;
  else
    current_state <= next_state;
end

// Next state
always @(*) begin
  next_state = current_state;
  case(current_state)

    INITIAL_STATE: begin
      if(start_i)
        next_state = LOADING_RADICAND_STATE;
      else 
      next_state = INITIAL_STATE;
    end

    LOADING_RADICAND_STATE: begin
      next_state = SYNC_RST_STATE;
    end

    SYNC_RST_STATE: begin
      next_state = ENABLING_COUNTER_STATE;
    end

    ENABLING_COUNTER_STATE: begin
      if(max_value_of_counter_i)
        next_state = LOAD_SQRT_STATE;
      else 
        next_state = ENABLING_COUNTER_STATE;
    end

    LOAD_SQRT_STATE: begin
      next_state = INITIAL_STATE;
    end

    default: begin
      next_state = INITIAL_STATE;
    end
  endcase
end

// Moore FSM
always @(*) begin

  case (current_state)
  INITIAL_STATE: begin
    ready_o               = 1'b1;
    load_radicand_o       = 1'b0;
    shift_radicand_o      = 1'b0;
    sync_reset_o          = 1'b0;
    shift_partial_sqrt_o  = 1'b0;
    load_remainder_o      = 1'b0;
    sqrt_register_o       = 1'b0;
    enable_counter_o      = 1'b0;	 
  end

  LOADING_RADICAND_STATE: begin
    load_radicand_o       = 1'b1;
    shift_radicand_o      = 1'b0;
    sync_reset_o          = 1'b0;
    shift_partial_sqrt_o  = 1'b0;
    load_remainder_o      = 1'b0;
    sqrt_register_o       = 1'b0;
    ready_o               = 1'b0;
    enable_counter_o      = 1'b0;	 
  end

  SYNC_RST_STATE: begin
    sync_reset_o          = 1'b1;
    shift_partial_sqrt_o  = 1'b1;
    load_remainder_o      = 1'b1;
    load_radicand_o       = 1'b0;
    shift_radicand_o      = 1'b0;
    sqrt_register_o       = 1'b0;
    ready_o               = 1'b0;
    enable_counter_o      = 1'b0;	 
  end

  ENABLING_COUNTER_STATE: begin
    shift_radicand_o      = 1'b1;
    shift_partial_sqrt_o  = 1'b1;
    load_remainder_o      = 1'b1;
    enable_counter_o      = 1'b1;
    load_radicand_o       = 1'b0;
    sync_reset_o          = 1'b0;
    sqrt_register_o       = 1'b0;
    ready_o               = 1'b0;
	 
  end

  LOAD_SQRT_STATE: begin
     sqrt_register_o       = 1'b1;
    load_radicand_o       = 1'b0;
    shift_radicand_o      = 1'b0;
    sync_reset_o          = 1'b0;
    shift_partial_sqrt_o  = 1'b0;
    load_remainder_o      = 1'b0;
    ready_o               = 1'b0;
    enable_counter_o      = 1'b0;	  
  end

  default: begin
    load_radicand_o       = 1'b0;
    shift_radicand_o      = 1'b0;
    sync_reset_o          = 1'b0;
    shift_partial_sqrt_o  = 1'b0;
    load_remainder_o      = 1'b0;
    sqrt_register_o       = 1'b0;
    ready_o               = 1'b0;
    enable_counter_o      = 1'b0;
  end
  endcase

end

endmodule


module sqrt_trigger
(
	// Input Ports
	input wire clk,
	input wire reset,
	input wire signal_i,

	// Output Ports
	output wire trigger_o
);


localparam [1:0]
    IDLE       = 2'b00,
    SIGNAL     = 2'b01,
    NOT_SIGNAL = 2'b10;

reg [1:0] state;
reg trigger_reg;

wire not_signal_w;



assign not_signal_w = signal_i;
/*------------------------------------------------------------------------------------------*/
/*Asignacion de estado*/

always @(posedge clk or negedge reset) begin

if(reset == 1'b0) begin 
		state <= IDLE;
end
else begin
		case(state)
		
		IDLE:
			if(not_signal_w == 1'b1)
				state <= SIGNAL;
			else
				state <= IDLE;
				
		SIGNAL:
				state <= NOT_SIGNAL;
		
		NOT_SIGNAL:
			if (not_signal_w == 1'b1)
				state <= NOT_SIGNAL;
			else 
				state <= IDLE;
		
		default:
				state <= IDLE;

		endcase
	end
end//end always
/*------------------------------------------------------------------------------------------*/
/*Salida de control, proceso combintorio*/
always @(*)
begin
	case(state)
		IDLE: 
			begin
				trigger_reg=1'b0;
			end

		SIGNAL: 
			begin
				trigger_reg=1'b1;
			end
			
		NOT_SIGNAL: 
			begin
				trigger_reg=1'b0;
			end

	default: 		
		begin 
				trigger_reg=1'b0;
		end
	endcase
end




assign trigger_o = trigger_reg;

endmodule




