`timescale 1ns/1ps
// Five-stage educational RV32I datapath. Zero-wait-state separate instruction/data ports.
module rv32i_core(
    input logic clk, rst_n,
    output logic [31:0] imem_addr,
    input logic [31:0] imem_rdata,
    output logic [31:0] dmem_addr, dmem_wdata,
    output logic [3:0] dmem_wstrb,
    output logic dmem_read,
    input logic [31:0] dmem_rdata,
    output logic trapped,
    output logic [31:0] trap_pc
);
    logic [31:0] rf [0:31];
    logic [31:0] pc;
    // IF/ID, ID/EX, EX/MEM, MEM/WB pipeline registers.
    logic if_v, ex_v, mem_v, wb_v;
    logic [31:0] if_pc, if_insn, ex_pc, ex_insn, ex_rs1_data, ex_rs2_data;
    logic [4:0] ex_rs1, ex_rs2, mem_rd, wb_rd;
    logic mem_regwrite, mem_load, mem_store, wb_regwrite;
    logic [2:0] mem_f3;
    logic [31:0] mem_result, mem_store_data, wb_data;
    logic [31:0] a,b,imm_i,imm_s,imm_b,imm_u,imm_j;
    logic [31:0] alu, target, load_data, shifted_load;
    logic [4:0] ex_rd, id_rs1,id_rs2;
    logic [6:0] op, f7, id_op;
    logic [2:0] f3;
    logic ex_regwrite,ex_load,ex_store,redirect,illegal,branch_taken;
    logic stall,id_uses1,id_uses2;
    integer i;
    assign imem_addr=pc;
    assign id_rs1=if_insn[19:15];
    assign id_rs2=if_insn[24:20];
    assign id_op=if_insn[6:0];
    assign id_uses1=(id_op==7'h33 || id_op==7'h13 || id_op==7'h03 || id_op==7'h23 || id_op==7'h63 || id_op==7'h67);
    assign id_uses2=(id_op==7'h33 || id_op==7'h23 || id_op==7'h63);
    assign op=ex_insn[6:0]; assign f3=ex_insn[14:12]; assign f7=ex_insn[31:25]; assign ex_rd=ex_insn[11:7];
    assign imm_i={{20{ex_insn[31]}},ex_insn[31:20]};
    assign imm_s={{20{ex_insn[31]}},ex_insn[31:25],ex_insn[11:7]};
    assign imm_b={{19{ex_insn[31]}},ex_insn[31],ex_insn[7],ex_insn[30:25],ex_insn[11:8],1'b0};
    assign imm_u={ex_insn[31:12],12'b0};
    assign imm_j={{11{ex_insn[31]}},ex_insn[31],ex_insn[19:12],ex_insn[20],ex_insn[30:21],1'b0};
    assign stall=if_v && ex_v && ex_load && ex_rd!=0 &&
                 ((id_uses1 && id_rs1==ex_rd) || (id_uses2 && id_rs2==ex_rd));
    // Newest available result has priority; a load in MEM cannot forward until WB.
    always_comb begin
        a=ex_rs1_data; b=ex_rs2_data;
        if(wb_v && wb_regwrite && wb_rd!=0 && wb_rd==ex_rs1) a=wb_data;
        if(wb_v && wb_regwrite && wb_rd!=0 && wb_rd==ex_rs2) b=wb_data;
        if(mem_v && mem_regwrite && !mem_load && mem_rd!=0 && mem_rd==ex_rs1) a=mem_result;
        if(mem_v && mem_regwrite && !mem_load && mem_rd!=0 && mem_rd==ex_rs2) b=mem_result;
    end
    // Decode/execute: all base integer computational, branch, jump and aligned load/store forms.
    always_comb begin
        alu=0; target=ex_pc+4; ex_regwrite=0; ex_load=0; ex_store=0;
        redirect=0; illegal=0; branch_taken=0;
        case(op)
            7'h37: begin alu=imm_u; ex_regwrite=1; end // LUI
            7'h17: begin alu=ex_pc+imm_u; ex_regwrite=1; end // AUIPC
            7'h6f: begin alu=ex_pc+4; ex_regwrite=1; redirect=1; target=ex_pc+imm_j; end
            7'h67: begin
                alu=ex_pc+4; ex_regwrite=1; redirect=1; target=(a+imm_i)&32'hfffffffe;
                if(f3!=0) illegal=1;
            end
            7'h63: begin
                case(f3)
                    0: branch_taken=(a==b);
                    1: branch_taken=(a!=b);
                    4: branch_taken=($signed(a)<$signed(b));
                    5: branch_taken=($signed(a)>=$signed(b));
                    6: branch_taken=(a<b);
                    7: branch_taken=(a>=b);
                    default: illegal=1;
                endcase
                redirect=branch_taken; target=ex_pc+imm_b;
            end
            7'h03: begin
                alu=a+imm_i; ex_regwrite=1; ex_load=1;
                case(f3)
                    0,4: ;
                    1,5: if(alu[0]) illegal=1;
                    2: if(alu[1:0]!=0) illegal=1;
                    default: illegal=1;
                endcase
            end
            7'h23: begin
                alu=a+imm_s; ex_store=1;
                case(f3)
                    0: ;
                    1: if(alu[0]) illegal=1;
                    2: if(alu[1:0]!=0) illegal=1;
                    default: illegal=1;
                endcase
            end
            7'h13: begin
                ex_regwrite=1;
                case(f3)
                    0: alu=a+imm_i;
                    2: alu={31'b0,($signed(a)<$signed(imm_i))};
                    3: alu={31'b0,(a<imm_i)};
                    4: alu=a^imm_i;
                    6: alu=a|imm_i;
                    7: alu=a&imm_i;
                    1: begin alu=a<<imm_i[4:0]; if(f7!=0) illegal=1; end
                    5: begin
                        if(f7==7'h20) alu=$signed(a)>>>imm_i[4:0];
                        else if(f7==0) alu=a>>imm_i[4:0];
                        else illegal=1;
                    end
                    default: illegal=1;
                endcase
            end
            7'h33: begin
                ex_regwrite=1;
                case(f3)
                    0: if(f7==0) alu=a+b; else if(f7==7'h20) alu=a-b; else illegal=1;
                    1: begin alu=a<<b[4:0]; if(f7!=0) illegal=1; end
                    2: begin alu={31'b0,($signed(a)<$signed(b))}; if(f7!=0) illegal=1; end
                    3: begin alu={31'b0,(a<b)}; if(f7!=0) illegal=1; end
                    4: begin alu=a^b; if(f7!=0) illegal=1; end
                    5: if(f7==0) alu=a>>b[4:0]; else if(f7==7'h20) alu=$signed(a)>>>b[4:0]; else illegal=1;
                    6: begin alu=a|b; if(f7!=0) illegal=1; end
                    7: begin alu=a&b; if(f7!=0) illegal=1; end
                    default: illegal=1;
                endcase
            end
            7'h0f: if(f3!=0) illegal=1; // FENCE: ordered, single-cycle memory interface
            7'h73: illegal=1; // SYSTEM: stop and expose trap PC (no privileged handler).
            default: illegal=1;
        endcase
        if(redirect && target[1:0]!=0) illegal=1;
    end
    assign dmem_addr={mem_result[31:2],2'b00};
    assign dmem_read=mem_v && mem_load;
    always_comb begin
        dmem_wstrb=0; dmem_wdata=mem_store_data<<(8*mem_result[1:0]);
        if(mem_v && mem_store) begin
            case(mem_f3)
                0: dmem_wstrb=4'b0001<<mem_result[1:0];
                1: dmem_wstrb=4'b0011<<mem_result[1:0];
                2: dmem_wstrb=4'b1111;
                default: dmem_wstrb=0;
            endcase
        end
        shifted_load=dmem_rdata>>(8*mem_result[1:0]);
        case(mem_f3)
            0: load_data={{24{shifted_load[7]}},shifted_load[7:0]};
            1: load_data={{16{shifted_load[15]}},shifted_load[15:0]};
            2: load_data=dmem_rdata;
            4: load_data={24'b0,shifted_load[7:0]};
            5: load_data={16'b0,shifted_load[15:0]};
            default: load_data=0;
        endcase
    end
    always_ff @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            pc<=0; if_v<=0; ex_v<=0; mem_v<=0; wb_v<=0;
            if_pc<=0; if_insn<=0; ex_pc<=0; ex_insn<=0;
            ex_rs1<=0; ex_rs2<=0; ex_rs1_data<=0; ex_rs2_data<=0;
            mem_rd<=0; mem_result<=0; mem_store_data<=0; mem_f3<=0;
            mem_regwrite<=0; mem_load<=0; mem_store<=0;
            wb_rd<=0; wb_regwrite<=0; wb_data<=0; trapped<=0; trap_pc<=0;
            for(i=0;i<32;i=i+1) rf[i]<=0;
        end else begin
            if(wb_v && wb_regwrite && wb_rd!=0) rf[wb_rd]<=wb_data;
            rf[0]<=0;
            wb_v<=mem_v; wb_rd<=mem_rd; wb_regwrite<=mem_regwrite;
            wb_data<=mem_load?load_data:mem_result;
            mem_v<=ex_v && !illegal; mem_rd<=ex_rd; mem_regwrite<=ex_regwrite;
            mem_load<=ex_load; mem_store<=ex_store; mem_result<=alu; mem_store_data<=b; mem_f3<=f3;
            if(trapped) begin if_v<=0; ex_v<=0; end
            else if(ex_v && illegal) begin
                trapped<=1; trap_pc<=ex_pc; if_v<=0; ex_v<=0;
            end else if(ex_v && redirect) begin
                // Flush younger instructions; redirect in EX.
                pc<=target; if_v<=0; ex_v<=0;
            end else if(stall) begin
                // Preserve IF/ID + PC; insert bubble in EX.
                ex_v<=0;
            end else begin
                ex_v<=if_v; ex_pc<=if_pc; ex_insn<=if_insn;
                ex_rs1<=id_rs1; ex_rs2<=id_rs2;
                ex_rs1_data<=(id_rs1!=0 && wb_v && wb_regwrite && wb_rd==id_rs1)?wb_data:rf[id_rs1];
                ex_rs2_data<=(id_rs2!=0 && wb_v && wb_regwrite && wb_rd==id_rs2)?wb_data:rf[id_rs2];
                if_v<=1; if_pc<=pc; if_insn<=imem_rdata; pc<=pc+4;
            end
        end
    end
endmodule
