`timescale 1ns / 1ps

module AESEncrypt128_DUT_tb;

    // --- Signals for DUT interface ---
    reg [127:0] data;
    reg [127:0] key; // 128-bit key (Nk=4, 4*32 bits)
    reg clk;
    reg reset;
    wire [127:0] out;
    wire done;

    // --- Test Vector and Parameters ---
    parameter KEY_VEC       = 128'h10A58869D74BE5A374CF867CFB473859; //
    parameter PLAINTEXT_VEC = 128'h00000000000000000000000000000000; //
    parameter CIPHERTEXT_VEC= 128'h6D251E6944B051E04EAA6FB4DBF78465; // Expected result
    parameter CLK_PERIOD    = 10; // 10ns for 100MHz clock

    // --- Instantiate the Device Under Test (DUT) ---
    AESEncrypt128_DUT dut (
        .data(data),
        .key(key),
        .clk(clk),
        .reset(reset),
        .out(out),
        .done(done)
    );

    // --- Clock Generation ---
    initial begin
        clk = 1'b0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    // --- Test Sequence ---
    initial begin
        // 1. Initial Reset
        $display("--- Starting Simulation ---");
        reset = 1'b1;
        data  = 128'h0;
        key   = 128'h0;
        #(2 * CLK_PERIOD) reset = 1'b0; // Hold reset for 2 clock cycles

        // 2. Load Key and Initial Data (Pipeline Stage 0)
        $display("Loading Key and Initial Data...");
        key  = KEY_VEC;
        data = PLAINTEXT_VEC;

        // 3. Wait for Key Expansion to complete and the first block to finish encryption
        // AES-128 has 10 rounds (Nr=10). Key expansion takes time, and then the first block
        // takes Nr+1 = 11 cycles to move through the pipeline (1 cycle for initial AddRoundKey, 10 for rounds).
        // The KeyExpansion is likely sequential and will take 44 clock cycles (TOTAL_WORDS) plus setup.
        // We will simply wait for the 'done' signal to assert.
        
        $display("Waiting for Key Expansion and Encryption to finish...");
        wait(done); 
        #(CLK_PERIOD); // Wait one extra clock cycle to sample the stable output

        // 4. Check Result
        $display("Encryption Done. Final Output: %h", out);
        $display("Expected Ciphertext: %h", CIPHERTEXT_VEC);

        if (out === CIPHERTEXT_VEC) begin
            $display("!!! TEST PASSED !!!");
        end else begin
            $display("!!! TEST FAILED !!!");
            $display("Mismatched Output: Expected %h, Got %h", CIPHERTEXT_VEC, out);
        end

        // 5. Conclude Simulation
        $finish;
    end

    // Monitor key stages for debugging (optional)
    initial begin
        $monitor("Time=%0t | clk=%b, reset=%b, done=%b | Key: %h | Data: %h | Output: %h",
                 $time, clk, reset, done, key, data, out);
    end

endmodule