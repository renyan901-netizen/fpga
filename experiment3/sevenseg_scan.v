module sevenseg_scan (
    input  wire        clk,
    input  wire [31:0] hex_data,
    input  wire [7:0]  digit_enable,
    input  wire [7:0]  digit_dash,
    output reg  [6:0]  ledag,
    output reg  [2:0]  sel
);

    localparam integer CLK_FREQ_HZ    = 50_000_000;
    localparam integer SCAN_DIGIT_HZ  = 1000;
    localparam integer SCAN_DIVIDER   = CLK_FREQ_HZ / (SCAN_DIGIT_HZ * 8);
    localparam integer SCAN_CNT_WIDTH = 13;

    reg [SCAN_CNT_WIDTH-1:0] scan_counter = {SCAN_CNT_WIDTH{1'b0}};
    reg [2:0]                scan_index   = 3'd0;
    reg [3:0]                current_hex;
    reg                      current_en;
    reg [6:0]                seg_raw;

    function [6:0] hex_to_seg;
        input [3:0] hex;
        begin
            case (hex)
                4'h0: hex_to_seg = 7'b0111111;
                4'h1: hex_to_seg = 7'b0000110;
                4'h2: hex_to_seg = 7'b1011011;
                4'h3: hex_to_seg = 7'b1001111;
                4'h4: hex_to_seg = 7'b1100110;
                4'h5: hex_to_seg = 7'b1101101;
                4'h6: hex_to_seg = 7'b1111101;
                4'h7: hex_to_seg = 7'b0000111;
                4'h8: hex_to_seg = 7'b1111111;
                4'h9: hex_to_seg = 7'b1101111;
                4'hA: hex_to_seg = 7'b1110111;
                4'hB: hex_to_seg = 7'b1111100;
                4'hC: hex_to_seg = 7'b0111001;
                4'hD: hex_to_seg = 7'b1011110;
                4'hE: hex_to_seg = 7'b1111001;
                4'hF: hex_to_seg = 7'b1110001;
                default: hex_to_seg = 7'b0000000;
            endcase
        end
    endfunction

    always @(posedge clk) begin
        if (scan_counter == SCAN_DIVIDER - 1) begin
            scan_counter <= {SCAN_CNT_WIDTH{1'b0}};
            scan_index <= scan_index + 1'b1;
        end else begin
            scan_counter <= scan_counter + 1'b1;
        end
    end

    always @(*) begin
        case (scan_index)
            3'd0: begin
                current_hex = hex_data[3:0];
                current_en  = digit_enable[0];
            end
            3'd1: begin
                current_hex = hex_data[7:4];
                current_en  = digit_enable[1];
            end
            3'd2: begin
                current_hex = hex_data[11:8];
                current_en  = digit_enable[2];
            end
            3'd3: begin
                current_hex = hex_data[15:12];
                current_en  = digit_enable[3];
            end
            3'd4: begin
                current_hex = hex_data[19:16];
                current_en  = digit_enable[4];
            end
            3'd5: begin
                current_hex = hex_data[23:20];
                current_en  = digit_enable[5];
            end
            3'd6: begin
                current_hex = hex_data[27:24];
                current_en  = digit_enable[6];
            end
            default: begin
                current_hex = hex_data[31:28];
                current_en  = digit_enable[7];
            end
        endcase

        sel = scan_index;
        if (!current_en) begin
            seg_raw = 7'b0000000;
        end else if (digit_dash[scan_index]) begin
            seg_raw = 7'b1000000;
        end else begin
            seg_raw = hex_to_seg(current_hex);
        end
        ledag = seg_raw;
    end

endmodule
