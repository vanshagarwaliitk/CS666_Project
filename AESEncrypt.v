// --- Corrected AESEncrypt.v (Pipelined Version, Simplified Indexing) ---
module AESEncrypt #(parameter Nk = 4, parameter Nr = 10) (
    input [127:0] data,
    input [((Nr + 1) * 128) - 1:0] allKeys,
    input keyExpansionDone,
    input clk,
    input reset,
    output done,
    output reg [127:0] state
);

    // Constants for indexing
    localparam TOTAL_STAGES = Nr + 1; // 11
    localparam TOTAL_BITS = TOTAL_STAGES * 128; // 1408 bits for AES-128
    localparam ROUND_BITS = Nr * 128; // 1280 bits

    // Pipeline Registers: (Nr+1) stages of 128 bits each.
    // Indexing: Stage 0 (initial AddRoundKey) is at the MSB side (index: TOTAL_BITS-1 -: 128)
    // Stage Nr (final round) is at the LSB side (index: 127 -: 128)
    reg [TOTAL_BITS - 1:0] state_reg_packed;
    reg [Nr:0] done_reg_packed; 
    
    // Internal Round Wires: Nr (10) states of 128 bits each.
    // Indexing: Round 1 is at the MSB side (index: ROUND_BITS-1 -: 128)
    // Round Nr is at the LSB side (index: 127 -: 128)
    wire [ROUND_BITS-1:0] subByteWire_packed;
    wire [ROUND_BITS-1:0] shiftRowsWire_packed;
    wire [(Nr-1)*128-1:0] mixColumnsWire_packed; // Nr-1 (9) states of 128 bits each
    wire [ROUND_BITS-1:0] nextStateWire_packed;

    // Helper functions (safe for procedural use)
    // Function to calculate the LSB index for a 128-bit block at stage 'k' (0 to Nr) in state_reg_packed
    function integer state_reg_lsb;
        input integer k;
        state_reg_lsb = (Nr - k) * 128;
    endfunction
    
    // Function to calculate the LSB index for a 128-bit block at round 'i' (1 to Nr) in an Nr*128-sized wire
    function integer round_wire_lsb;
        input integer i;
        round_wire_lsb = (Nr - i) * 128;
    endfunction
    
    // Function to calculate the LSB index for a 128-bit block at round 'i' (1 to Nr-1) in an (Nr-1)*128-sized wire
    function integer mix_wire_lsb; // FIX: Corrected typo 'inte=ger' to 'integer'
        input integer i;
        mix_wire_lsb = (Nr - 1 - i) * 128;
    endfunction
    
    // --- Stage 0: Initial AddRoundKey ---
    // Key 0 is the highest (MSB) 128 bits of allKeys
    wire [127:0] key_0 = allKeys[TOTAL_BITS - 1 -: 128];
    wire [127:0] state_0_out = data ^ key_0; 

    // --- Instantiate Sub-Modules for Rounds 1 to Nr (Combinatorial logic) ---
    genvar i;
    generate 
        for (i = 1; i <= Nr; i = i + 1) begin : RoundPipeline
            
            // Calculate slice indices for this round 'i'
            localparam ROUND_OUT_LSB = round_wire_lsb(i); // LSB for output of Round i wires
            localparam ROUND_IN_LSB = state_reg_lsb(i-1); // LSB for input from register Stage i-1

            // 1. Input State for Round i: comes from the output of the PREVIOUS stage (i-1)
            wire [127:0] round_in_state;
            if (i == 1) begin
                // Round 1 Input comes from state_reg_packed at stage 0
                assign round_in_state = state_reg_packed[ROUND_IN_LSB + 127 : ROUND_IN_LSB];
            end else begin
                // Round i Input comes from nextStateWire_packed output of round i-1
                assign round_in_state = nextStateWire_packed[round_wire_lsb(i-1) + 127 : round_wire_lsb(i-1)];
            end

            // 2. Round Operations: Outputs connect directly to their specific packed wire slices
            
            // SubBytes
			SubBytes sub(.oriBytes(round_in_state), .subBytes(subByteWire_packed[ROUND_OUT_LSB + 127 : ROUND_OUT_LSB]));
            // ShiftRows
			ShiftRows shift(.in(subByteWire_packed[ROUND_OUT_LSB + 127 : ROUND_OUT_LSB]), .out(shiftRowsWire_packed[ROUND_OUT_LSB + 127 : ROUND_OUT_LSB]));

            // Key for Round i (Key 1 to Key 10) - FIX: Changed from localparam to wire
            wire [127:0] ROUND_KEY_wire; 
            assign ROUND_KEY_wire = allKeys[TOTAL_BITS - 1 - (i * 128) -: 128];

            if (i < Nr) begin : MixAndAdd
                // MixColumns (Round 1 to Round 9)
                localparam MIX_OUT_LSB = mix_wire_lsb(i);
                MixColumns mix(.stateIn(shiftRowsWire_packed[ROUND_OUT_LSB + 127 : ROUND_OUT_LSB]), .stateOut(mixColumnsWire_packed[MIX_OUT_LSB + 127 : MIX_OUT_LSB]));
                // AddRoundKey
                AddRoundKey add_key(.state(mixColumnsWire_packed[MIX_OUT_LSB + 127 : MIX_OUT_LSB]), .roundKey(ROUND_KEY_wire), .stateOut(nextStateWire_packed[ROUND_OUT_LSB + 127 : ROUND_OUT_LSB]));
            end else begin : FinalRoundAdd
                // Final round (i == Nr) skips MixColumns
                // AddRoundKey
                AddRoundKey add_key_final(.state(shiftRowsWire_packed[ROUND_OUT_LSB + 127 : ROUND_OUT_LSB]), .roundKey(ROUND_KEY_wire), .stateOut(nextStateWire_packed[ROUND_OUT_LSB + 127 : ROUND_OUT_LSB]));
            end
        end
    endgenerate

    // --- Sequential Logic: Pipeline Registers ---
    // REMOVED: 'integer j;' as it is no longer needed for the unrolled loop below.

    always @(posedge clk) begin
        if (reset) begin
            // Reset all pipeline registers
            state_reg_packed <= {TOTAL_BITS{1'b0}};
            done_reg_packed <= {(Nr + 1){1'b0}};
            state <= 128'b0;
        end else if (keyExpansionDone) begin
            
            // Shift pipeline control signals (done_reg[j] <= done_reg[j-1])
            done_reg_packed[Nr:1] <= done_reg_packed[Nr-1:0];
            
            // A new block is entering Stage 0
            done_reg_packed[0] <= 1'b1; 

            // 1. Load Stage 0 (output of initial AddRoundKey)
            // state_reg_lsb(0) = 10 * 128 = 1280
            state_reg_packed[1280 + 127 : 1280] <= state_0_out; 
            
            // 2. Load Stages 1 through Nr (FIX: Unrolled loop to avoid variable part-select error)
            // Stage j gets output from Round j
            // Note: Verilog-2001 slicing [start +: width] is used for clarity (equivalent to [start+width-1 : start])

            // j=1 (Stage 1 receives Round 1 output): state_reg_lsb(1)=1152, round_wire_lsb(1)=1152
            state_reg_packed[1152 +: 128] <= nextStateWire_packed[1152 +: 128]; 
            // j=2 (Stage 2 receives Round 2 output): state_reg_lsb(2)=1024, round_wire_lsb(2)=1024
            state_reg_packed[1024 +: 128] <= nextStateWire_packed[1024 +: 128]; 
            // j=3 (Stage 3 receives Round 3 output): state_reg_lsb(3)=896, round_wire_lsb(3)=896
            state_reg_packed[896 +: 128] <= nextStateWire_packed[896 +: 128]; 
            // j=4 (Stage 4 receives Round 4 output): state_reg_lsb(4)=768, round_wire_lsb(4)=768
            state_reg_packed[768 +: 128] <= nextStateWire_packed[768 +: 128]; 
            // j=5 (Stage 5 receives Round 5 output): state_reg_lsb(5)=640, round_wire_lsb(5)=640
            state_reg_packed[640 +: 128] <= nextStateWire_packed[640 +: 128]; 
            // j=6 (Stage 6 receives Round 6 output): state_reg_lsb(6)=512, round_wire_lsb(6)=512
            state_reg_packed[512 +: 128] <= nextStateWire_packed[512 +: 128]; 
            // j=7 (Stage 7 receives Round 7 output): state_reg_lsb(7)=384, round_wire_lsb(7)=384
            state_reg_packed[384 +: 128] <= nextStateWire_packed[384 +: 128]; 
            // j=8 (Stage 8 receives Round 8 output): state_reg_lsb(8)=256, round_wire_lsb(8)=256
            state_reg_packed[256 +: 128] <= nextStateWire_packed[256 +: 128]; 
            // j=9 (Stage 9 receives Round 9 output): state_reg_lsb(9)=128, round_wire_lsb(9)=128
            state_reg_packed[128 +: 128] <= nextStateWire_packed[128 +: 128]; 
            // j=10 (Stage 10 receives Round 10 output): state_reg_lsb(10)=0, round_wire_lsb(10)=0
            state_reg_packed[0 +: 128] <= nextStateWire_packed[0 +: 128]; 
            
            // Final Output (Output of stage Nr)
            state <= state_reg_packed[state_reg_lsb(Nr) + 127 : state_reg_lsb(Nr)]; 
        end
    end
    
    // Output assignment
    assign done = done_reg_packed[Nr];

endmodule