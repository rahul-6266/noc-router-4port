`timescale 1ns/1ps

module noc_router_4port #(
    parameter integer DATA_WIDTH = 32,
    parameter integer FIFO_DEPTH = 4,
    parameter [1:0]   X_COORD    = 2'd1,
    parameter [1:0]   Y_COORD    = 2'd1
) (
    input  wire                    clk,
    input  wire                    rst_n,
    input  wire [3:0]              in_valid,
    output wire [3:0]              in_ready,
    input  wire [4*DATA_WIDTH-1:0] in_data,
    output reg  [3:0]              out_valid,
    input  wire [3:0]              out_ready,
    output reg  [4*DATA_WIDTH-1:0] out_data
);
    localparam integer NUM_PORTS = 4;
    localparam integer NUM_VCS   = 2;
    localparam integer PTR_W     = $clog2(FIFO_DEPTH);

    reg [DATA_WIDTH-1:0] fifo_mem [0:NUM_PORTS-1][0:NUM_VCS-1][0:FIFO_DEPTH-1];
    reg [PTR_W-1:0]      wr_ptr   [0:NUM_PORTS-1][0:NUM_VCS-1];
    reg [PTR_W-1:0]      rd_ptr   [0:NUM_PORTS-1][0:NUM_VCS-1];
    reg [PTR_W:0]        fifo_cnt [0:NUM_PORTS-1][0:NUM_VCS-1];

    wire [DATA_WIDTH-1:0] in_pkt [0:NUM_PORTS-1];
    wire                  in_vc  [0:NUM_PORTS-1];
    reg  [1:0]            rr_ptr [0:NUM_PORTS-1];

    genvar gp;
    generate
        for (gp = 0; gp < NUM_PORTS; gp = gp + 1) begin : g_in
            assign in_pkt[gp]   = in_data[(gp+1)*DATA_WIDTH-1 : gp*DATA_WIDTH];
            assign in_vc[gp]    = in_pkt[gp][DATA_WIDTH-5];
            assign in_ready[gp] = (fifo_cnt[gp][in_vc[gp]] < FIFO_DEPTH[PTR_W:0]);
        end
    endgenerate

    function automatic [1:0] route_xy;
        input [3:0] dest_xy;
        reg [1:0] dx;
        reg [1:0] dy;
        begin
            dx = dest_xy[3:2];
            dy = dest_xy[1:0];
            if (dx > X_COORD)      route_xy = 2'd1;
            else if (dx < X_COORD) route_xy = 2'd3;
            else if (dy > Y_COORD) route_xy = 2'd0;
            else                   route_xy = 2'd2;
        end
    endfunction

    integer p, v, k;
    reg [3:0]            vc_pop_en [0:1];
    reg [1:0]            win_port;
    reg                  win_vc;
    reg                  found;
    reg [1:0]            cand_p;
    reg [DATA_WIDTH-1:0] head_pkt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            out_valid <= 4'b0000;
            out_data  <= {(4*DATA_WIDTH){1'b0}};
            for (p = 0; p < NUM_PORTS; p = p + 1) begin
                rr_ptr[p] <= 2'd0;
                for (v = 0; v < NUM_VCS; v = v + 1) begin
                    wr_ptr[p][v]   <= {PTR_W{1'b0}};
                    rd_ptr[p][v]   <= {PTR_W{1'b0}};
                    fifo_cnt[p][v] <= {(PTR_W+1){1'b0}};
                    for (k = 0; k < FIFO_DEPTH; k = k + 1) begin
                        fifo_mem[p][v][k] <= {DATA_WIDTH{1'b0}};
                    end
                end
            end
        end else begin
            vc_pop_en[0] = 4'b0000;
            vc_pop_en[1] = 4'b0000;

            for (p = 0; p < NUM_PORTS; p = p + 1) begin
                if (out_valid[p] && out_ready[p]) begin
                    out_valid[p] <= 1'b0;
                end

                if (!out_valid[p] || out_ready[p]) begin
                    found    = 1'b0;
                    win_port = 2'd0;
                    win_vc   = 1'b0;

                    for (k = 0; k < NUM_PORTS; k = k + 1) begin
                        cand_p = rr_ptr[p] + k[1:0];
                        for (v = 0; v < NUM_VCS; v = v + 1) begin
                            if (!found && (fifo_cnt[cand_p][v] > 0)) begin
                                head_pkt = fifo_mem[cand_p][v][rd_ptr[cand_p][v]];
                                if (route_xy(head_pkt[DATA_WIDTH-1 : DATA_WIDTH-4]) == p[1:0]) begin
                                    found    = 1'b1;
                                    win_port = cand_p;
                                    win_vc   = v[0];
                                end
                            end
                        end
                    end

                    if (found) begin
                        out_valid[p] <= 1'b1;
                        out_data[(p+1)*DATA_WIDTH-1 : p*DATA_WIDTH] <= fifo_mem[win_port][win_vc][rd_ptr[win_port][win_vc]];
                        vc_pop_en[win_vc][win_port] = 1'b1;
                        rr_ptr[p] <= win_port + 2'd1;
                    end
                end
            end

            for (p = 0; p < NUM_PORTS; p = p + 1) begin
                for (v = 0; v < NUM_VCS; v = v + 1) begin
                    if (in_valid[p] && in_ready[p] && (in_vc[p] == v[0])) begin
                        fifo_mem[p][v][wr_ptr[p][v]] <= in_pkt[p];
                        wr_ptr[p][v] <= wr_ptr[p][v] + 1'b1;
                        if (!vc_pop_en[v][p]) begin
                            fifo_cnt[p][v] <= fifo_cnt[p][v] + 1'b1;
                        end
                    end else if (vc_pop_en[v][p]) begin
                        fifo_cnt[p][v] <= fifo_cnt[p][v] - 1'b1;
                    end

                    if (vc_pop_en[v][p]) begin
                        rd_ptr[p][v] <= rd_ptr[p][v] + 1'b1;
                    end
                end
            end
        end
    end
endmodule
