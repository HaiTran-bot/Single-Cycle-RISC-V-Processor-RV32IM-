`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/16/2025 12:42:38 PM
// Design Name: 
// Module Name: tb_processor
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////
module processor_tb;

    // Inputs
    reg clock_proc;
    reg clock_mem;
    reg rst;

    // Outputs
    wire halt;

    Processor uut (
        .clock_proc(clock_proc),
        .clock_mem(clock_mem),
        .rst(rst),
        .halt(halt)
    );

    
    initial begin
        clock_proc = 0;
        clock_mem = 0;
        
        forever begin
            #5 clock_proc = 1;  // T=5: PC update
            #5 clock_mem = 1;   // T=10: Fetch Inst
            #5 clock_proc = 0;  // T=15
            #5 clock_mem = 0;   // T=20: Mem Access / Prep Writeback
        end
    end

    initial begin

        rst = 1;
        
        #50;
        
        rst = 0;
        $display("=== Simulation Started ===");
        $display("Time\t\tPC\t\tInstr\t\tOpcode\t\tRegWE\tRD\tWriteData");

        #10000; 
        $display("TIMEOUT: Simulation ran too long without HALT.");
        $finish;
    end

    always @(posedge halt) begin
        $display("=== HALT Detected ===");
        $display("Simulation finished successfully at time %t", $time);
        #20; 
        $finish;
    end
    always @(posedge clock_proc) begin
        if (!rst) begin
            $display("%0t\t%h\t%h\t%b\t%b\t%d\t%h", 
                     $time, 
                     uut.datapath.pcCurrent, 
                     uut.datapath.inst_from_imem,
                     uut.datapath.inst_opcode,
                     uut.datapath.reg_we,
                     uut.datapath.inst_rd,
                     uut.datapath.reg_rd_data
            );
        end
    end
endmodule