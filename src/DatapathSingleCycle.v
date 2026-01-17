    `timescale 1ns / 1ns
    
    // registers are 32 bits in RV32
    `define REG_SIZE 31
    
    // RV opcodes are 7 bits
    `define OPCODE_SIZE 6
    
    // Don't forget your previous ALUs
    //`include "divider_unsigned.v"
    //`include "cla.v"
    
    module RegFile (
        input      [        4:0] rd,
        input      [`REG_SIZE:0] rd_data,
        input      [        4:0] rs1,
        output reg [`REG_SIZE:0] rs1_data,
        input      [        4:0] rs2,
        output reg [`REG_SIZE:0] rs2_data,
        input                    clk,
        input                    we,
        input                    rst
    );
      localparam NumRegs = 32;
     // wire [`REG_SIZE:0] regs[0:NumRegs-1];
      reg [`REG_SIZE:0] regs[0:NumRegs-1];
      integer i;
      //write
      always @(posedge clk) begin
        if (rst) begin
          for (i = 0; i < NumRegs; i = i + 1) begin
            regs[i] <= 0;
          end
        end else if (we && (rd != 0)) begin
          regs[rd] <= rd_data;
        end
      end
      //read
      always @(*) begin
        rs1_data = (rs1 == 0) ? 0 : regs[rs1];
        rs2_data = (rs2 == 0) ? 0 : regs[rs2];
      end
      // TODO: your code here
    
    endmodule
    
    module DatapathSingleCycle (
        input                    clk,
        input                    rst,
        output reg               halt,
        output     [`REG_SIZE:0] pc_to_imem,
        input      [`REG_SIZE:0] inst_from_imem,
        // addr_to_dmem is a read-write port
        output reg [`REG_SIZE:0] addr_to_dmem,
        input      [`REG_SIZE:0] load_data_from_dmem,
        output reg [`REG_SIZE:0] store_data_to_dmem,
        output reg [        3:0] store_we_to_dmem
    );
    
      // components of the instruction
      wire [           6:0] inst_funct7;
      wire [           4:0] inst_rs2;
      wire [           4:0] inst_rs1;
      wire [           2:0] inst_funct3;
      wire [           4:0] inst_rd;
      wire [`OPCODE_SIZE:0] inst_opcode;
    
      // split R-type instruction - see section 2.2 of RiscV spec
      assign {inst_funct7, inst_rs2, inst_rs1, inst_funct3, inst_rd, inst_opcode} = inst_from_imem;
    
      // setup for I, S, B & J type instructions
      // I - short immediates and loads
      wire [11:0] imm_i;
      assign imm_i = inst_from_imem[31:20];
      wire [ 4:0] imm_shamt = inst_from_imem[24:20];
    
      // S - stores
      wire [11:0] imm_s;
      assign imm_s = {inst_funct7, inst_rd};
    
      // B - conditionals
      wire [12:0] imm_b;
      assign {imm_b[12], imm_b[10:1], imm_b[11], imm_b[0]} = {inst_funct7, inst_rd, 1'b0};
    
      // J - unconditional jumps
      wire [20:0] imm_j;
      assign {imm_j[20], imm_j[10:1], imm_j[11], imm_j[19:12], imm_j[0]} = {inst_from_imem[31:12], 1'b0};
    
      wire [`REG_SIZE:0] imm_i_sext = {{20{imm_i[11]}}, imm_i[11:0]};
      wire [`REG_SIZE:0] imm_s_sext = {{20{imm_s[11]}}, imm_s[11:0]};
      wire [`REG_SIZE:0] imm_b_sext = {{19{imm_b[12]}}, imm_b[12:0]};
      wire [`REG_SIZE:0] imm_j_sext = {{11{imm_j[20]}}, imm_j[20:0]};
    
      // opcodes - see section 19 of RiscV spec
      localparam [`OPCODE_SIZE:0] OpLoad    = 7'b00_000_11;
      localparam [`OPCODE_SIZE:0] OpStore   = 7'b01_000_11;
      localparam [`OPCODE_SIZE:0] OpBranch  = 7'b11_000_11;
      localparam [`OPCODE_SIZE:0] OpJalr    = 7'b11_001_11;
      localparam [`OPCODE_SIZE:0] OpMiscMem = 7'b00_011_11;
      localparam [`OPCODE_SIZE:0] OpJal     = 7'b11_011_11;
    
      localparam [`OPCODE_SIZE:0] OpRegImm  = 7'b00_100_11;
      localparam [`OPCODE_SIZE:0] OpRegReg  = 7'b01_100_11;
      localparam [`OPCODE_SIZE:0] OpEnviron = 7'b11_100_11;
    
      localparam [`OPCODE_SIZE:0] OpAuipc   = 7'b00_101_11;
      localparam [`OPCODE_SIZE:0] OpLui     = 7'b01_101_11;
    
      wire inst_lui    = (inst_opcode == OpLui    );
      wire inst_auipc  = (inst_opcode == OpAuipc  );
      wire inst_jal    = (inst_opcode == OpJal    );
      wire inst_jalr   = (inst_opcode == OpJalr   );
    
      wire inst_beq    = (inst_opcode == OpBranch ) & (inst_from_imem[14:12] == 3'b000);
      wire inst_bne    = (inst_opcode == OpBranch ) & (inst_from_imem[14:12] == 3'b001);
      wire inst_blt    = (inst_opcode == OpBranch ) & (inst_from_imem[14:12] == 3'b100);
      wire inst_bge    = (inst_opcode == OpBranch ) & (inst_from_imem[14:12] == 3'b101);
      wire inst_bltu   = (inst_opcode == OpBranch ) & (inst_from_imem[14:12] == 3'b110);
      wire inst_bgeu   = (inst_opcode == OpBranch ) & (inst_from_imem[14:12] == 3'b111);
    
      wire inst_lb     = (inst_opcode == OpLoad   ) & (inst_from_imem[14:12] == 3'b000);
      wire inst_lh     = (inst_opcode == OpLoad   ) & (inst_from_imem[14:12] == 3'b001);
      wire inst_lw     = (inst_opcode == OpLoad   ) & (inst_from_imem[14:12] == 3'b010);
      wire inst_lbu    = (inst_opcode == OpLoad   ) & (inst_from_imem[14:12] == 3'b100);
      wire inst_lhu    = (inst_opcode == OpLoad   ) & (inst_from_imem[14:12] == 3'b101);
    
      wire inst_sb     = (inst_opcode == OpStore  ) & (inst_from_imem[14:12] == 3'b000);
      wire inst_sh     = (inst_opcode == OpStore  ) & (inst_from_imem[14:12] == 3'b001);
      wire inst_sw     = (inst_opcode == OpStore  ) & (inst_from_imem[14:12] == 3'b010);
    
      wire inst_addi   = (inst_opcode == OpRegImm ) & (inst_from_imem[14:12] == 3'b000);
      wire inst_slti   = (inst_opcode == OpRegImm ) & (inst_from_imem[14:12] == 3'b010);
      wire inst_sltiu  = (inst_opcode == OpRegImm ) & (inst_from_imem[14:12] == 3'b011);
      wire inst_xori   = (inst_opcode == OpRegImm ) & (inst_from_imem[14:12] == 3'b100);
      wire inst_ori    = (inst_opcode == OpRegImm ) & (inst_from_imem[14:12] == 3'b110);
      wire inst_andi   = (inst_opcode == OpRegImm ) & (inst_from_imem[14:12] == 3'b111);
    
      wire inst_slli   = (inst_opcode == OpRegImm ) & (inst_from_imem[14:12] == 3'b001) & (inst_from_imem[31:25] == 7'd0      );
      wire inst_srli   = (inst_opcode == OpRegImm ) & (inst_from_imem[14:12] == 3'b101) & (inst_from_imem[31:25] == 7'd0      );
      wire inst_srai   = (inst_opcode == OpRegImm ) & (inst_from_imem[14:12] == 3'b101) & (inst_from_imem[31:25] == 7'b0100000);
    
      wire inst_add    = (inst_opcode == OpRegReg ) & (inst_from_imem[14:12] == 3'b000) & (inst_from_imem[31:25] == 7'd0      );
      wire inst_sub    = (inst_opcode == OpRegReg ) & (inst_from_imem[14:12] == 3'b000) & (inst_from_imem[31:25] == 7'b0100000);
      wire inst_sll    = (inst_opcode == OpRegReg ) & (inst_from_imem[14:12] == 3'b001) & (inst_from_imem[31:25] == 7'd0      );
      wire inst_slt    = (inst_opcode == OpRegReg ) & (inst_from_imem[14:12] == 3'b010) & (inst_from_imem[31:25] == 7'd0      );
      wire inst_sltu   = (inst_opcode == OpRegReg ) & (inst_from_imem[14:12] == 3'b011) & (inst_from_imem[31:25] == 7'd0      );
      wire inst_xor    = (inst_opcode == OpRegReg ) & (inst_from_imem[14:12] == 3'b100) & (inst_from_imem[31:25] == 7'd0      );
      wire inst_srl    = (inst_opcode == OpRegReg ) & (inst_from_imem[14:12] == 3'b101) & (inst_from_imem[31:25] == 7'd0      );
      wire inst_sra    = (inst_opcode == OpRegReg ) & (inst_from_imem[14:12] == 3'b101) & (inst_from_imem[31:25] == 7'b0100000);
      wire inst_or     = (inst_opcode == OpRegReg ) & (inst_from_imem[14:12] == 3'b110) & (inst_from_imem[31:25] == 7'd0      );
      wire inst_and    = (inst_opcode == OpRegReg ) & (inst_from_imem[14:12] == 3'b111) & (inst_from_imem[31:25] == 7'd0      );
    
      wire inst_mul    = (inst_opcode == OpRegReg ) & (inst_from_imem[31:25] == 7'd1  ) & (inst_from_imem[14:12] == 3'b000    );
      wire inst_mulh   = (inst_opcode == OpRegReg ) & (inst_from_imem[31:25] == 7'd1  ) & (inst_from_imem[14:12] == 3'b001    );
      wire inst_mulhsu = (inst_opcode == OpRegReg ) & (inst_from_imem[31:25] == 7'd1  ) & (inst_from_imem[14:12] == 3'b010    );
      wire inst_mulhu  = (inst_opcode == OpRegReg ) & (inst_from_imem[31:25] == 7'd1  ) & (inst_from_imem[14:12] == 3'b011    );
      wire inst_div    = (inst_opcode == OpRegReg ) & (inst_from_imem[31:25] == 7'd1  ) & (inst_from_imem[14:12] == 3'b100    );
      wire inst_divu   = (inst_opcode == OpRegReg ) & (inst_from_imem[31:25] == 7'd1  ) & (inst_from_imem[14:12] == 3'b101    );
      wire inst_rem    = (inst_opcode == OpRegReg ) & (inst_from_imem[31:25] == 7'd1  ) & (inst_from_imem[14:12] == 3'b110    );
      wire inst_remu   = (inst_opcode == OpRegReg ) & (inst_from_imem[31:25] == 7'd1  ) & (inst_from_imem[14:12] == 3'b111    );
    
      wire inst_ecall  = (inst_opcode == OpEnviron) & (inst_from_imem[31:7] == 25'd0  );
      wire inst_fence  = (inst_opcode == OpMiscMem);
    
      // program counter
      reg [`REG_SIZE:0] pcNext, pcCurrent;
      always @(posedge clk) begin
        if (rst) begin
          pcCurrent <= 32'd0;
        end else begin
          pcCurrent <= pcNext;
        end
      end
      assign pc_to_imem = pcCurrent;
        
      // cycle/inst._from_imem counters
      reg [`REG_SIZE:0] cycles_current, num_inst_current;
      always @(posedge clk) begin
        if (rst) begin
          cycles_current <= 0;
          num_inst_current <= 0;
        end else begin
          cycles_current <= cycles_current + 1;
          if (!rst) begin
            num_inst_current <= num_inst_current + 1;
          end
        end
      end
    
      // NOTE: don't rename your RegFile instance as the tests expect it to be `rf`
      // TODO: you will need to edit the port connections, however.
      wire [`REG_SIZE:0] rs1_data;
      wire [`REG_SIZE:0] rs2_data;
      reg reg_we;
      reg [`REG_SIZE:0] reg_rd_data;  
      RegFile rf (
        .clk      (clk),
        .rst      (rst),
        .we       (reg_we),
        .rd       (inst_rd),
        .rd_data  (reg_rd_data),
        .rs1      (inst_rs1),
        .rs2      (inst_rs2),
        .rs1_data (rs1_data),
        .rs2_data (rs2_data)
      );
    // Instantiate CLA adder
      reg [`REG_SIZE:0] add_a, add_b;
      reg add_cin;
      wire [`REG_SIZE:0] add_sum;
      cla adder (
        .a(add_a),
        .b(add_b),
        .cin(add_cin),
        .sum(add_sum)
      );
      // Instantiate divider
      reg [`REG_SIZE:0] div_dividend, div_divisor;
      wire [`REG_SIZE:0] div_quot, div_rem;
      divider_unsigned divider (
        .i_dividend(div_dividend),
        .i_divisor(div_divisor),
        .o_quotient(div_quot),
        .o_remainder(div_rem)
      );
      reg [63:0] mul_temp;
      reg [63:0] mulh_temp;
      reg [63:0] mulhsu_temp;
      reg [63:0] mulhu_temp;
      reg neg_quot;
      reg neg_rem;
      reg [31:0] abs_rs1;
      reg [31:0] abs_rs2;
      reg [31:0] u_quot;
      reg [31:0] u_rem;
      reg [7:0]  selected_byte;
      reg [15:0] selected_halfword;
      reg [`REG_SIZE:0] load_data_final;
      reg illegal_inst;   
      reg taken;
      always @(*) begin
        illegal_inst = 1'b0;
        pcNext = pcCurrent + 32'd4;
        reg_we = 0;
        reg_rd_data = 32'd0;
        addr_to_dmem = 32'd0;
        store_data_to_dmem = 32'd0;
        store_we_to_dmem = 4'b0000;
        halt = 0;
        add_a = 32'd0;
        add_b = 32'd0;
        add_cin = 0;
        div_dividend = 32'd0;
        div_divisor = 32'd0;
        mul_temp = 0;
        mulh_temp = 0;
        mulhsu_temp = 0;
        mulhu_temp = 0;
        neg_quot = 0;
        neg_rem = 0;
        abs_rs1 = 0;
        abs_rs2 = 0;
        u_quot = 0;
        u_rem = 0;
        case (inst_opcode)
          OpLui: begin
            reg_we = (inst_rd != 0); //not allow write to x0
            reg_rd_data = {inst_from_imem[31:12], 12'b0};
            // TODO: start here by implementing lui
          end
          OpAuipc: begin
            //illegal_inst = 1'b1;
            reg_we = (inst_rd != 0);
            reg_rd_data = pcCurrent + {inst_from_imem[31:12], 12'b0};
          end
          OpJal: begin
            reg_we = (inst_rd != 0);
            reg_rd_data = pcCurrent + 32'd4;
            pcNext = pcCurrent + imm_j_sext; 
          end
          OpJalr: begin
            reg_we = (inst_rd != 0);
            reg_rd_data = pcCurrent + 32'd4;
            pcNext = (rs1_data + imm_i_sext) & ~32'h1; //hay 1111...110 (32 bits) and 32'hFFFFFFFE
          end 
          OpBranch: begin
            if (inst_beq && (rs1_data == rs2_data)) begin
              pcNext = pcCurrent + imm_b_sext;
            end else if (inst_bne && (rs1_data != rs2_data)) begin
              pcNext = pcCurrent + imm_b_sext;
            end else if (inst_blt && ($signed(rs1_data) < $signed(rs2_data))) begin
              pcNext = pcCurrent + imm_b_sext;
            end else if (inst_bge && ($signed(rs1_data) >= $signed(rs2_data))) begin
              pcNext = pcCurrent + imm_b_sext;
            end else if (inst_bltu && (rs1_data < rs2_data)) begin
              pcNext = pcCurrent + imm_b_sext;
            end else if (inst_bgeu && (rs1_data >= rs2_data)) begin
              pcNext = pcCurrent + imm_b_sext;
            end
          end
          OpLoad: begin
            addr_to_dmem = rs1_data + imm_i_sext;
            reg_we = (inst_rd != 0);
          // (base on last 2 bit)
          case (addr_to_dmem[1:0])
            2'b00: selected_byte = load_data_from_dmem[7:0];
            2'b01: selected_byte = load_data_from_dmem[15:8];
            2'b10: selected_byte = load_data_from_dmem[23:16];
            2'b11: selected_byte = load_data_from_dmem[31:24];
          endcase
        
          if (addr_to_dmem[1] == 1'b0) // Addr 0, 1
            selected_halfword = load_data_from_dmem[15:0];
          else // Addr 2, 3
            selected_halfword = load_data_from_dmem[31:16];
        //sign ex
          if (inst_lb)
            load_data_final = {{24{selected_byte[7]}}, selected_byte};
          else if (inst_lh)
            load_data_final = {{16{selected_halfword[15]}}, selected_halfword};
          else if (inst_lw)
            load_data_final = load_data_from_dmem;
          else if (inst_lbu)
            load_data_final = {{24{1'b0}}, selected_byte};
          else if (inst_lhu)
            load_data_final = {{16{1'b0}}, selected_halfword};
          else
            illegal_inst = 1'b1;
        
          reg_rd_data = load_data_final;
          end
          OpStore: begin
          addr_to_dmem = rs1_data + imm_s_sext;
          case (addr_to_dmem[1:0])
                2'b00: store_data_to_dmem = rs2_data;
                2'b01: store_data_to_dmem = rs2_data << 8;
                2'b10: store_data_to_dmem = rs2_data << 16;
                2'b11: store_data_to_dmem = rs2_data << 24;
            endcase
    
          //last 2 bit again
          if (inst_sb)
            store_we_to_dmem = 4'b0001 << addr_to_dmem[1:0];
          else if (inst_sh)
            store_we_to_dmem = (addr_to_dmem[1] == 1'b0) ? 4'b0011 : 4'b1100; 
          else if (inst_sw)
            store_we_to_dmem = 4'b1111; 
          else
            illegal_inst = 1'b1;
          end
          OpRegImm: begin
            reg_we = (inst_rd != 0);
            if (inst_addi) begin
              add_a = rs1_data;
              add_b = imm_i_sext;
              add_cin = 0;
              reg_rd_data = add_sum;
            end else if (inst_slti) reg_rd_data = ($signed(rs1_data) < $signed(imm_i_sext)) ? 32'd1 : 32'd0;
            else if (inst_sltiu) reg_rd_data = (rs1_data < imm_i_sext) ? 32'd1 : 32'd0;
            else if (inst_xori) reg_rd_data = rs1_data ^ imm_i_sext;
            else if (inst_ori) reg_rd_data = rs1_data | imm_i_sext;
            else if (inst_andi) reg_rd_data = rs1_data & imm_i_sext;
            else if (inst_slli) reg_rd_data = rs1_data << imm_shamt;
            else if (inst_srli) reg_rd_data = rs1_data >> imm_shamt;
            else if (inst_srai) reg_rd_data = $signed(rs1_data) >>> imm_shamt;
            else illegal_inst = 1;
          end
          OpRegReg: begin
            reg_we = (inst_rd != 0);
            if (inst_add) begin
              add_a = rs1_data;
              add_b = rs2_data;
              add_cin = 0;
              reg_rd_data = add_sum;
            end else if (inst_sub) begin
              add_a = rs1_data;
              add_b = ~rs2_data;
              add_cin = 1'b1;
              reg_rd_data = add_sum;
            end else if (inst_sll) reg_rd_data = rs1_data << rs2_data[4:0];
            else if (inst_slt) reg_rd_data = ($signed(rs1_data) < $signed(rs2_data)) ? 32'd1 : 32'd0;
            else if (inst_sltu) reg_rd_data = (rs1_data < rs2_data) ? 32'd1 : 32'd0;
            else if (inst_xor) reg_rd_data = rs1_data ^ rs2_data;
            else if (inst_srl) reg_rd_data = rs1_data >> rs2_data[4:0];
            else if (inst_sra) reg_rd_data = $signed(rs1_data) >>> rs2_data[4:0];
            else if (inst_or) reg_rd_data = rs1_data | rs2_data;
            else if (inst_and) reg_rd_data = rs1_data & rs2_data;
            else if (inst_mul) begin
            mul_temp = rs1_data*rs2_data;
            reg_rd_data = mul_temp[31:0];
            end
            else if (inst_mulh) begin
            mulh_temp = ($signed(rs1_data) * $signed(rs2_data));
            reg_rd_data = mulh_temp[63:32];
            end
            else if (inst_mulhsu) begin
            mulhsu_temp = $signed({{32{rs1_data[31]}}, rs1_data}) * $signed({32'b0, rs2_data});
            reg_rd_data = mulhsu_temp[63:32];
            end
            else if (inst_mulhu) begin
            mulhu_temp = {32'b0, rs1_data} * {32'b0, rs2_data};
            reg_rd_data = mulhu_temp[63:32];
            end
            else if (inst_div) begin
              if(rs2_data == 0) reg_rd_data = 32'hFFFFFFFF;
              else if (rs1_data == 32'h80000000 && rs2_data == 32'hFFFFFFFF) 
              reg_rd_data = 32'h80000000;
              else begin
              neg_quot = rs1_data[31] ^ rs2_data[31];
              neg_rem = rs1_data[31];
              abs_rs1 = rs1_data[31] ? (~rs1_data + 32'd1) : rs1_data;
              abs_rs2 = rs2_data[31] ? (~rs2_data + 32'd1) : rs2_data;
              div_dividend = abs_rs1;
              div_divisor = abs_rs2;
              u_quot = div_quot;
              u_rem = div_rem;
              reg_rd_data = neg_quot ? (~u_quot + 32'd1) : u_quot;
              end
            end else if (inst_divu) begin
              div_dividend = rs1_data;
              div_divisor = rs2_data;
              reg_rd_data = div_quot;
            end else if (inst_rem) begin
              neg_quot = rs1_data[31] ^ rs2_data[31]; //detect sign
              neg_rem = rs1_data[31];
              abs_rs1 = rs1_data[31] ? (~rs1_data + 32'd1) : rs1_data;
              abs_rs2 = rs2_data[31] ? (~rs2_data + 32'd1) : rs2_data;
              div_dividend = abs_rs1;
              div_divisor = abs_rs2;
              u_quot = div_quot;
              u_rem = div_rem;
              reg_rd_data = neg_rem ? (~u_rem + 32'd1) : u_rem; //complement2 if neg
            end else if (inst_remu) begin
              div_dividend = rs1_data;
              div_divisor = rs2_data;
              reg_rd_data = div_rem;
            end else illegal_inst = 1;
          end
          OpMiscMem: begin
            //do nothing
          end
          OpEnviron: begin
            if (inst_ecall) halt = 1;
            else illegal_inst = 1;
          end
          default: begin
            illegal_inst = 1'b1;
          end
        endcase
      end
    
    endmodule
    
    /* A memory module that supports 1-cycle reads and writes, with one read-only port
     * and one read+write port.
     */
    module MemorySingleCycle #(
        parameter NUM_WORDS = 512
    ) (
      input                    rst,                 // rst for both imem and dmem
      input                    clock_mem,           // clock for both imem and dmem
      input      [`REG_SIZE:0] pc_to_imem,          // must always be aligned to a 4B boundary
      output reg [`REG_SIZE:0] inst_from_imem,      // the value at memory location pc_to_imem
      input      [`REG_SIZE:0] addr_to_dmem,        // must always be aligned to a 4B boundary
      output reg [`REG_SIZE:0] load_data_from_dmem, // the value at memory location addr_to_dmem
      input      [`REG_SIZE:0] store_data_to_dmem,  // the value to be written to addr_to_dmem, controlled by store_we_to_dmem
      // Each bit determines whether to write the corresponding byte of store_data_to_dmem to memory location addr_to_dmem.
      // E.g., 4'b1111 will write 4 bytes. 4'b0001 will write only the least-significant byte.
      input      [        3:0] store_we_to_dmem
    );
    
      // memory is arranged as an array of 4B words
      reg [`REG_SIZE:0] mem_array[0:NUM_WORDS-1];
    
      // preload instructions to mem_array
      initial begin
        $readmemh("mem_initial_contents.hex", mem_array);
      end
    
      localparam AddrMsb = $clog2(NUM_WORDS) + 1;
      localparam AddrLsb = 2;
    
      always @(posedge clock_mem) begin
        inst_from_imem <= mem_array[{pc_to_imem[AddrMsb:AddrLsb]}];
      end
    
      always @(negedge clock_mem) begin
       if (store_we_to_dmem[0]) begin
         mem_array[addr_to_dmem[AddrMsb:AddrLsb]][7:0] <= store_data_to_dmem[7:0];
       end
       if (store_we_to_dmem[1]) begin
         mem_array[addr_to_dmem[AddrMsb:AddrLsb]][15:8] <= store_data_to_dmem[15:8];
       end
       if (store_we_to_dmem[2]) begin
         mem_array[addr_to_dmem[AddrMsb:AddrLsb]][23:16] <= store_data_to_dmem[23:16];
       end
       if (store_we_to_dmem[3]) begin
         mem_array[addr_to_dmem[AddrMsb:AddrLsb]][31:24] <= store_data_to_dmem[31:24];
       end
       // dmem is "read-first": read returns value before the write
       load_data_from_dmem <= mem_array[{addr_to_dmem[AddrMsb:AddrLsb]}];
      end
    endmodule
    
    /*
    This shows the relationship between clock_proc and clock_mem. The clock_mem is
    phase-shifted 90° from clock_proc. You could think of one proc cycle being
    broken down into 3 parts. During part 1 (which starts @posedge clock_proc)
    the current PC is sent to the imem. In part 2 (starting @posedge clock_mem) we
    read from imem. In part 3 (starting @negedge clock_mem) we read/write memory and
    prepare register/PC updates, which occur at @posedge clock_proc.
    
            ____
     proc: |    |______
               ____
     mem:  ___|    |___
    */
    module Processor (
        input  clock_proc,
        input  clock_mem,
        input  rst,
        output halt
    );
    
      wire [`REG_SIZE:0] pc_to_imem, inst_from_imem, mem_data_addr, mem_data_loaded_value, mem_data_to_write;
      wire [        3:0] mem_data_we;
    
      // This wire is set by cocotb to the name of the currently-running test, to make it easier
      // to see what is going on in the waveforms.
      wire [(8*32)-1:0] test_case;
    
      MemorySingleCycle #(
          .NUM_WORDS(8192)
      ) memory (
        .rst                 (rst),
        .clock_mem           (clock_mem),
        // imem is read-only
        .pc_to_imem          (pc_to_imem),
        .inst_from_imem      (inst_from_imem),
        // dmem is read-write
        .addr_to_dmem        (mem_data_addr),
        .load_data_from_dmem (mem_data_loaded_value),
        .store_data_to_dmem  (mem_data_to_write),
        .store_we_to_dmem    (mem_data_we)
      );
    
      DatapathSingleCycle datapath (
        .clk                 (clock_proc),
        .rst                 (rst),
        .pc_to_imem          (pc_to_imem),
        .inst_from_imem      (inst_from_imem),
        .addr_to_dmem        (mem_data_addr),
        .store_data_to_dmem  (mem_data_to_write),
        .store_we_to_dmem    (mem_data_we),
        .load_data_from_dmem (mem_data_loaded_value),
        .halt                (halt)
      );
    
    endmodule
