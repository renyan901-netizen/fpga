module lab3_ram_rw (
    input  wire        sysclk,
    input  wire [3:0]  data_in,
    input  wire [4:0]  addr,
    input  wire        wr_en,
    input  wire        rd_en,
    output wire [6:0]  ledag,
    output wire [2:0]  sel,
    output wire        led1
);

    localparam integer CLK_FREQ_HZ      = 50_000_000;
    localparam integer BLINK_HALF_SEC   = CLK_FREQ_HZ / 2;
    localparam integer BLINK_CNT_WIDTH  = 25;
    localparam integer ACTION_TICK_HZ   = 2;
    localparam integer ACTION_DIVIDER   = CLK_FREQ_HZ / ACTION_TICK_HZ;
    localparam integer ACTION_CNT_WIDTH = 25;

    localparam [1:0] AUTO_IDLE  = 2'b00;
    localparam [1:0] AUTO_WRITE = 2'b01;
    localparam [1:0] AUTO_READ  = 2'b10;

    wire pll_clk;
    wire pll_locked;

    wire mode_auto;
    wire [4:0] manual_addr;

    wire conflict_mode;
    wire manual_write_mode;
    wire manual_read_mode;
    wire manual_idle_mode;
    wire auto_write_mode;
    wire auto_read_mode;
    wire auto_idle_mode;
    wire [1:0] current_auto_state;

    reg [BLINK_CNT_WIDTH-1:0]  blink_counter = {BLINK_CNT_WIDTH{1'b0}};
    reg                        blink_state   = 1'b0;
    wire                       blink_tick;

    reg [ACTION_CNT_WIDTH-1:0] action_counter = {ACTION_CNT_WIDTH{1'b0}};
    wire                       action_tick;

    wire [4:0] ram_addr;
    wire [3:0] ram_data;
    wire       ram_wren;
    wire       ram_rden;
    wire [3:0] ram_q;

    reg        rd_en_d          = 1'b0;
    reg        read_pending_1   = 1'b0;
    reg        read_pending_2   = 1'b0;
    reg        read_stage_auto  = 1'b0;
    reg [4:0]  read_addr_stage  = 5'd0;
    reg [31:0] read_valid_map   = 32'b0;
    reg [3:0]  read_data_cache [0:31];

    reg [1:0]  last_auto_state  = AUTO_IDLE;
    reg [3:0]  auto_write_addr_reg  = 4'd0;
    reg [3:0]  auto_write_addr_show = 4'd0;
    reg [3:0]  auto_write_data_show = 4'd9;
    reg        auto_write_valid     = 1'b0;
    reg [3:0]  auto_read_addr_reg   = 4'd0;
    reg [3:0]  auto_read_addr_show  = 4'd0;
    reg [3:0]  auto_read_data_show  = 4'd0;
    reg        auto_read_valid      = 1'b0;

    reg [31:0] hex_data;
    reg [7:0]  digit_enable;
    reg [7:0]  digit_dash;

    assign mode_auto         = addr[4];
    assign manual_addr       = {1'b0, addr[3:0]};
    assign conflict_mode     = wr_en & rd_en;
    assign manual_write_mode = ~mode_auto & wr_en & ~rd_en;
    assign manual_read_mode  = ~mode_auto & rd_en & ~wr_en;
    assign manual_idle_mode  = ~mode_auto & ~wr_en & ~rd_en;
    assign auto_write_mode   = mode_auto & wr_en & ~rd_en;
    assign auto_read_mode    = mode_auto & rd_en & ~wr_en;
    assign auto_idle_mode    = mode_auto & ~wr_en & ~rd_en;
    assign current_auto_state = auto_write_mode ? AUTO_WRITE :
                                auto_read_mode  ? AUTO_READ  : AUTO_IDLE;

    assign blink_tick  = (blink_counter == BLINK_HALF_SEC - 1);
    assign action_tick = (action_counter == ACTION_DIVIDER - 1);

    pll u_pll (
        .inclk0 (sysclk),
        .c0     (pll_clk),
        .locked (pll_locked)
    );

    always @(posedge pll_clk) begin
        if (!pll_locked || !conflict_mode) begin
            blink_counter <= {BLINK_CNT_WIDTH{1'b0}};
            blink_state   <= 1'b0;
        end else if (blink_tick) begin
            blink_counter <= {BLINK_CNT_WIDTH{1'b0}};
            blink_state   <= ~blink_state;
        end else begin
            blink_counter <= blink_counter + 1'b1;
        end
    end

    always @(posedge pll_clk) begin
        if (!pll_locked || !mode_auto || conflict_mode || (current_auto_state == AUTO_IDLE)) begin
            action_counter <= {ACTION_CNT_WIDTH{1'b0}};
        end else if (action_tick) begin
            action_counter <= {ACTION_CNT_WIDTH{1'b0}};
        end else begin
            action_counter <= action_counter + 1'b1;
        end
    end

    always @(posedge pll_clk) begin
        if (!pll_locked) begin
            rd_en_d             <= 1'b0;
            read_pending_1      <= 1'b0;
            read_pending_2      <= 1'b0;
            read_stage_auto     <= 1'b0;
            read_addr_stage     <= 5'd0;
            read_valid_map      <= 32'b0;
            last_auto_state     <= AUTO_IDLE;
            auto_write_addr_reg <= 4'd0;
            auto_write_addr_show <= 4'd0;
            auto_write_data_show <= 4'd9;
            auto_write_valid     <= 1'b0;
            auto_read_addr_reg   <= 4'd0;
            auto_read_addr_show  <= 4'd0;
            auto_read_data_show  <= 4'd0;
            auto_read_valid      <= 1'b0;
        end else begin
            rd_en_d <= manual_read_mode;

            if (current_auto_state != last_auto_state) begin
                last_auto_state <= current_auto_state;
                if (current_auto_state == AUTO_WRITE) begin
                    auto_write_addr_reg  <= 4'd0;
                    auto_write_addr_show <= 4'd0;
                    auto_write_data_show <= 4'd9;
                    auto_write_valid     <= 1'b0;
                end
                if (current_auto_state == AUTO_READ) begin
                    auto_read_addr_reg   <= 4'd0;
                    auto_read_addr_show  <= 4'd0;
                    auto_read_data_show  <= 4'd0;
                    auto_read_valid      <= 1'b0;
                end
            end else begin
                last_auto_state <= current_auto_state;
            end

            if (manual_write_mode) begin
                read_valid_map[manual_addr] <= 1'b0;
            end

            if (auto_write_mode && action_tick) begin
                read_valid_map[{1'b0, auto_write_addr_reg}] <= 1'b0;
                auto_write_addr_show <= auto_write_addr_reg;
                auto_write_data_show <= 4'd9 - auto_write_addr_reg;
                auto_write_valid     <= 1'b1;
                if (auto_write_addr_reg == 4'd9) begin
                    auto_write_addr_reg <= 4'd0;
                end else begin
                    auto_write_addr_reg <= auto_write_addr_reg + 1'b1;
                end
            end

            if (!read_pending_1 && !read_pending_2) begin
                if (manual_read_mode && !rd_en_d) begin
                    read_pending_1  <= 1'b1;
                    read_stage_auto <= 1'b0;
                    read_addr_stage <= manual_addr;
                end else if (auto_read_mode && action_tick) begin
                    read_pending_1   <= 1'b1;
                    read_stage_auto  <= 1'b1;
                    read_addr_stage  <= {1'b0, auto_read_addr_reg};
                    auto_read_addr_show <= auto_read_addr_reg;
                    if (auto_read_addr_reg == 4'd9) begin
                        auto_read_addr_reg <= 4'd0;
                    end else begin
                        auto_read_addr_reg <= auto_read_addr_reg + 1'b1;
                    end
                end
            end else if (read_pending_1) begin
                read_pending_1 <= 1'b0;
                read_pending_2 <= 1'b1;
            end else if (read_pending_2) begin
                read_pending_2 <= 1'b0;
                read_valid_map[read_addr_stage]   <= 1'b1;
                read_data_cache[read_addr_stage]  <= ram_q;
                if (read_stage_auto) begin
                    auto_read_data_show <= ram_q;
                    auto_read_valid     <= 1'b1;
                end
            end
        end
    end

    assign ram_addr = (read_pending_1 || read_pending_2) ? read_addr_stage :
                      (auto_read_mode && action_tick)     ? {1'b0, auto_read_addr_reg} :
                      auto_write_mode                     ? {1'b0, auto_write_addr_reg} :
                                                            manual_addr;
    assign ram_data = auto_write_mode ? (4'd9 - auto_write_addr_reg) : data_in;
    assign ram_wren = manual_write_mode | (auto_write_mode & action_tick);
    assign ram_rden = manual_read_mode | read_pending_1 | (auto_read_mode & action_tick);

    ram1 u_ram1 (
        .address (ram_addr),
        .clock   (pll_clk),
        .data    (ram_data),
        .rden    (ram_rden),
        .wren    (ram_wren),
        .q       (ram_q)
    );

    always @(*) begin
        hex_data     = 32'h0000_0000;
        digit_enable = 8'b0000_0000;
        digit_dash   = 8'b0000_0000;

        if (!conflict_mode && !mode_auto) begin
            hex_data[3:0]      = manual_addr[3:0];
            hex_data[7:4]      = data_in;
            hex_data[27:24]    = manual_addr[3:0];
            digit_enable[1:0]  = 2'b11;
            digit_enable[7:6]  = 2'b11;

            if (read_valid_map[manual_addr]) begin
                hex_data[31:28] = read_data_cache[manual_addr];
            end else begin
                digit_dash[7]   = 1'b1;
            end
        end

        if (!conflict_mode && mode_auto) begin
            digit_enable[1:0] = 2'b11;
            digit_enable[7:6] = 2'b11;

            if (auto_write_mode || auto_write_valid) begin
                hex_data[3:0] = auto_write_addr_show;
                hex_data[7:4] = auto_write_data_show;
            end else begin
                digit_dash[1:0] = 2'b11;
            end

            if (auto_read_mode || auto_read_valid) begin
                hex_data[27:24] = auto_read_addr_show;
                if (auto_read_valid) begin
                    hex_data[31:28] = auto_read_data_show;
                end else begin
                    digit_dash[7] = 1'b1;
                end
            end else begin
                digit_dash[7:6] = 2'b11;
            end
        end

        if (conflict_mode) begin
            hex_data[15:12] = 4'he;
            digit_enable[3] = 1'b1;
        end

        if (auto_idle_mode && !auto_write_valid) begin
            digit_dash[1:0] = 2'b11;
        end

        if (auto_idle_mode && !auto_read_valid) begin
            digit_dash[7:6] = 2'b11;
        end
    end

    assign led1 = conflict_mode ? blink_state : 1'b0;

    sevenseg_scan u_sevenseg_scan (
        .clk          (pll_clk),
        .hex_data     (hex_data),
        .digit_enable (digit_enable),
        .digit_dash   (digit_dash),
        .ledag        (ledag),
        .sel          (sel)
    );

endmodule
