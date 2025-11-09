module MixColumns(stateIn, stateOut);
	input [127:0] stateIn;
	output [127:0] stateOut;

	// Function to multiply by 2 (xtime in GF(2^8))
	function [7:0] xtime;
    input [7:0] in; // CRITICAL FIX: No leading spaces/tabs on this line
		if(in[7] == 1) xtime = (in << 1) ^ 8'h1B; 
		else xtime = in << 1; 
	endfunction

	genvar i;
	generate
		for(i = 0; i < 4; i = i + 1)begin: mixColumnsLoop
            // The mathematical logic is correct. Spaces in indexing removed.
            
            // s'0 = 2*s0 ^ 3*s1 ^ 1*s2 ^ 1*s3
			assign stateOut[32*i+24+:8] =  xtime(stateIn[32*i+24+:8]) ^ (xtime(stateIn[32*i+16+:8]) ^ stateIn[32*i+16+:8]) ^ stateIn[32*i+8 +:8] ^ stateIn[32*i +:8];
            
            // s'1 = 1*s0 ^ 2*s1 ^ 3*s2 ^ 1*s3
			assign stateOut[32*i+16+:8] =  xtime(stateIn[32*i+16+:8]) ^ (xtime(stateIn[32*i+8 +:8]) ^ stateIn[32*i+8 +:8]) ^ stateIn[32*i +:8] ^ stateIn[32*i+24+:8];
            
            // s'2 = 1*s0 ^ 1*s1 ^ 2*s2 ^ 3*s3
			assign stateOut[32*i+8 +:8] =  xtime(stateIn[32*i+8 +:8]) ^ (xtime(stateIn[32*i +:8]) ^ stateIn[32*i +:8]) ^ stateIn[32*i+24+:8] ^ stateIn[32*i+16+:8];
            
            // s'3 = 3*s0 ^ 1*s1 ^ 1*s2 ^ 2*s3
			assign stateOut[32*i +:8] =  xtime(stateIn[32*i +:8]) ^ (xtime(stateIn[32*i+24+:8]) ^ stateIn[32*i+24+:8]) ^ stateIn[32*i+16+:8] ^ stateIn[32*i+8 +:8];
		end
	endgenerate
endmodule
