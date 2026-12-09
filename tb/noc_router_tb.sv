`timescale 1ns/1ps

module noc_router_tb;
    localparam integer DATA_WIDTH = 32;
    localparam integer FIFO_DEPTH = 4;

    reg                     clk = 1'b0, rst_n = 1'b0;
    reg  [3:0]              in_valid = 4'b0000, out_ready = 4'b1111;
    wire [3:0]              in_ready, out_valid;
    reg  [4*DATA_WIDTH-1:0] in_data = 128'h0;
    wire [4*DATA_WIDTH-1:0] out_data;

    always #5 clk = ~clk;

    initial begin
        #300000;
        $display("FAIL [TIMEOUT]");
        $fatal(1);
    end

    noc_router_4port #(.DATA_WIDTH(DATA_WIDTH), .FIFO_DEPTH(FIFO_DEPTH)) dut (
        .clk(clk), .rst_n(rst_n),
        .in_valid(in_valid), .in_ready(in_ready), .in_data(in_data),
        .out_valid(out_valid), .out_ready(out_ready), .out_data(out_data)
    );

    reg        pkt_pending [0:255];
    reg [1:0]  pkt_exp_out [0:255];
    integer    sent_total = 0, rcvd_total = 0, cyc = 0;
    integer    cov_out_port [0:3];
    integer    cov_vc [0:1];

    function [31:0] make_pkt(input [1:0] dx, input [1:0] dy, input vc, input [15:0] seq);
        make_pkt = {dx, dy, vc, 11'h5A5, seq};
    endfunction

    function [1:0] exp_route(input [1:0] dx, input [1:0] dy);
        begin
            if (dx > 2'd1)      exp_route = 2'd1;
            else if (dx < 2'd1) exp_route = 2'd3;
            else if (dy > 2'd1) exp_route = 2'd0;
            else                exp_route = 2'd2;
        end
    endfunction

    integer i;
    always @(posedge clk) begin
        if (rst_n) begin
            cyc <= cyc + 1;
            for (i = 0; i < 4; i = i + 1) begin
                if (out_valid[i] && out_ready[i]) begin
                    reg [31:0] opkt;
                    reg [15:0] oseq;
                    opkt = out_data[i*32 +: 32];
                    oseq = opkt[15:0];
                    if (!pkt_pending[oseq[7:0]] || pkt_exp_out[oseq[7:0]] !== i[1:0]) begin
                        $display("FAIL seq=%0d port=%0d exp=%0d", oseq, i, pkt_exp_out[oseq[7:0]]);
                        $fatal(1);
                    end
                    pkt_pending[oseq[7:0]] = 1'b0;
                    rcvd_total = rcvd_total + 1;
                    cov_out_port[i] = cov_out_port[i] + 1;
                    cov_vc[opkt[27]] = cov_vc[opkt[27]] + 1;
                end
            end
        end
    end

    integer seed = 32'hABCD_1234, p;
    reg [1:0] dx, dy;
    reg       vc;

    initial begin
        $dumpfile("noc_router_tb.vcd");
        $dumpvars(0, noc_router_tb);
        for (i = 0; i < 256; i = i + 1) pkt_pending[i] = 1'b0;
        for (i = 0; i < 4; i = i + 1) cov_out_port[i] = 0;
        cov_vc[0] = 0; cov_vc[1] = 0;

        rst_n = 1'b0;
        repeat (3) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;

        while (sent_total < 120) begin
            @(negedge clk);
            seed = seed * 32'h41C6_4E6D + 32'h3039;
            out_ready = (seed[3:2] == 2'b00) ? 4'b0101 : 4'b1111;
            for (p = 0; p < 4; p = p + 1) begin
                seed = seed * 32'h41C6_4E6D + 32'h3039;
                if (in_ready[p] && seed[0] && sent_total < 120) begin
                    case (seed[2:1])
                        2'd0: begin dx = 2'd2; dy = 2'd1; end
                        2'd1: begin dx = 2'd0; dy = 2'd1; end
                        2'd2: begin dx = 2'd1; dy = 2'd2; end
                        2'd3: begin dx = 2'd1; dy = 2'd0; end
                    endcase
                    vc = seed[3];
                    in_valid[p] = 1'b1;
                    in_data[p*32 +: 32] = make_pkt(dx, dy, vc, sent_total[15:0]);
                    pkt_pending[sent_total[7:0]] = 1'b1;
                    pkt_exp_out[sent_total[7:0]] = exp_route(dx, dy);
                    sent_total = sent_total + 1;
                end else in_valid[p] = 1'b0;
            end
        end

        @(negedge clk);
        in_valid = 4'b0000; out_ready = 4'b1111;
        while (rcvd_total < sent_total) @(posedge clk);
        repeat (4) @(posedge clk);

        $display("ALL NOC ROUTER TESTS PASSED (%0d/%0d pkts in %0d cycles, N=%0d E=%0d S=%0d W=%0d)",
                 rcvd_total, sent_total, cyc, cov_out_port[0], cov_out_port[1], cov_out_port[2], cov_out_port[3]);
        $finish;
    end
endmodule
