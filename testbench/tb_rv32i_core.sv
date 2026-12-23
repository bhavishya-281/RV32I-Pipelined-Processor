`timescale 1ns/1ps
module tb_rv32i_core;
    logic clk=0,rst_n=0;
    wire [31:0] imem_addr,dmem_addr,dmem_wdata,trap_pc;
    wire [3:0] dmem_wstrb;
    wire dmem_read,trapped;
    logic [31:0] imem[0:63],dmem[0:63];
    wire [31:0] imem_rdata=imem[imem_addr[7:2]];
    wire [31:0] dmem_rdata=dmem[dmem_addr[7:2]];
    integer i,j,stalls=0;
    always #5 clk=~clk;
    rv32i_core dut(.*);
    always @(posedge clk) if(rst_n) begin
        for(integer k=0;k<4;k=k+1) if(dmem_wstrb[k]) dmem[dmem_addr[7:2]][k*8+:8]<=dmem_wdata[k*8+:8];
        if(dut.stall) stalls<=stalls+1;
    end
    function automatic [31:0] I(input integer imm,rs1,f3,rd,op);
        I={imm[11:0],rs1[4:0],f3[2:0],rd[4:0],op[6:0]};
    endfunction
    function automatic [31:0] R(input integer f7,rs2,rs1,f3,rd);
        R={f7[6:0],rs2[4:0],rs1[4:0],f3[2:0],rd[4:0],7'h33};
    endfunction
    function automatic [31:0] S(input integer imm,rs2,rs1,f3);
        S={imm[11:5],rs2[4:0],rs1[4:0],f3[2:0],imm[4:0],7'h23};
    endfunction
    function automatic [31:0] B(input integer imm,rs2,rs1,f3);
        B={imm[12],imm[10:5],rs2[4:0],rs1[4:0],f3[2:0],imm[4:1],imm[11],7'h63};
    endfunction
    function automatic [31:0] J(input integer imm,rd);
        J={imm[20],imm[10:1],imm[11],imm[19:12],rd[4:0],7'h6f};
    endfunction
    initial begin
        $dumpfile("rv32i.vcd"); $dumpvars(0,tb_rv32i_core);
        for(i=0;i<64;i=i+1) begin imem[i]=32'h00000013; dmem[i]=0; end
        imem[0]=I(5,0,0,1,7'h13);
        imem[1]=I(7,1,0,2,7'h13);   // x2=12 EX forwarding
        imem[2]=R(0,1,2,0,3);        // x3=17 MEM/WB forwarding
        imem[3]=S(0,3,0,2);           // sw x3,0(x0)
        imem[4]=I(0,0,2,4,7'h03);    // lw x4,0(x0)
        imem[5]=R(0,1,4,0,5);        // load-use: x5=22, exactly one stall
        imem[6]=B(8,5,5,0);          // taken, skip next instruction
        imem[7]=I(99,0,0,6,7'h13);
        imem[8]=I(-1,0,0,7,7'h13);
        imem[9]=S(1,7,0,0);          // sb at byte offset 1
        imem[10]=I(1,0,4,8,7'h03);   // lbu = 255
        imem[11]=I(1,0,0,9,7'h03);   // lb = -1
        imem[12]=J(8,10);            // jal x10 -> PC+4=52
        imem[13]=I(99,0,0,6,7'h13);
        imem[14]=I(0,0,0,0,7'h13);   // x0 unchanged
        imem[15]=32'h00100073;       // EBREAK stops the core
        repeat(4) @(negedge clk); rst_n=1;
        wait(trapped); repeat(5) @(negedge clk);
        if(dut.rf[1]!==5 || dut.rf[2]!==12 || dut.rf[3]!==17 || dut.rf[4]!==17 || dut.rf[5]!==22) $fatal(1,"forward/load");
        if(dut.rf[6]!==0 || dut.rf[10]!==52 || dut.rf[0]!==0) $fatal(1,"redirect/x0");
        if(dmem[0]!==32'h0000ff11 || dut.rf[8]!==255 || dut.rf[9]!==32'hffffffff) $fatal(1,"byte access");
        if(stalls!==1 || trap_pc!==60) $fatal(1,"stall/trap");
        $display("PASS: directed RV32I pipeline smoke test"); $finish;
    end
    initial #10000 $fatal(1,"timeout");
endmodule
