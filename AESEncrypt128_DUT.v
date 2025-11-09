// --- Corrected AESEncrypt128_DUT (Wrapper) ---
module AESEncrypt128_DUT(data,key,clk,reset,out,done);
    localparam Nk = 4;
    localparam Nr = 10;

    input [127:0] data;
    input [Nk * 32 - 1:0] key;
    input clk,reset;
    output [127:0] out;
    output done;
    
    wire [((Nr + 1) * 128) - 1:0] allKeys;
    wire keyExpansionDone;
    
    // Instantiate the new sequential KeyExpansion
    KeyExpansion #(
        .Nk(Nk), 
        .Nr(Nr)
    ) ke (
        .key(key), 
        .clk(clk), 
        .reset(reset), 
        .allKeys(allKeys), 
        .keyExpansionDone(keyExpansionDone)
    );
    
    // Instantiate the Pipelined AES Encrypt using named port association (CRITICAL FIX)
    AESEncrypt #(
        .Nk(Nk), 
        .Nr(Nr)
    ) aes (
        .data(data), 
        .allKeys(allKeys), 
        .keyExpansionDone(keyExpansionDone), 
        .clk(clk), 
        .reset(reset), 
        .done(done),
        .state(out) // Connects AESEncrypt's 'state' output to DUT's 'out' output
    );

endmodule