// --- Corrected SubBytes.v ---
module SubBytes(oriBytes, subBytes);
	input [127:0] oriBytes; // Original input bytes [cite: 53]
	output wire [127:0] subBytes; // Corresponding sub_bytes [cite: 53]
	
	genvar i;
	generate 
        // Iterate through the starting index (LSB) of each byte: 0, 8, 16, ..., 120
		for (i=0; i < 128; i = i + 8) begin: SubTableLoop
			// Instantiate SubTable for each 8-bit byte. [cite: 54]
            // oriBytes[i +: 8] is equivalent to oriBytes[i+7:i]
			SubTable s(
                .oriByte(oriBytes[i +: 8]), 
                .subByte(subBytes[i +: 8])
            );
		end
	endgenerate
endmodule
