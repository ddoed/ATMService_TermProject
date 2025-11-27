module sevenseg_p2(
    input        clk,
    input        rst,
    input [31:0] value, // 표시할 데이터 (Hex)

    output reg AR_SEG_A, AR_SEG_B, AR_SEG_C, AR_SEG_D,
    output reg AR_SEG_E, AR_SEG_F, AR_SEG_G, AR_SEG_DP,
    
    output reg AR_SEG_S0, AR_SEG_S1, AR_SEG_S2, AR_SEG_S3,
    output reg AR_SEG_S4, AR_SEG_S5, AR_SEG_S6, AR_SEG_S7
);
    // [수정 1] 10진수 분해 로직 제거 -> 단순 비트 슬라이싱 (Nibble)
    // value[31:28] -> hex_digit[7] (가장 왼쪽)
    // value[3:0]   -> hex_digit[0] (가장 오른쪽)
    wire [3:0] hex_digit [7:0];
    assign hex_digit[0] = value[3:0];
    assign hex_digit[1] = value[7:4];
    assign hex_digit[2] = value[11:8];
    assign hex_digit[3] = value[15:12];
    assign hex_digit[4] = value[19:16];
    assign hex_digit[5] = value[23:20];
    assign hex_digit[6] = value[27:24];
    assign hex_digit[7] = value[31:28];

    // 스캔 카운터
    reg [15:0] scan_cnt;
    reg [2:0]  digit_sel; // 0~7

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            scan_cnt <= 0;
            digit_sel <= 0;
        end else begin
            scan_cnt <= scan_cnt + 1;
            if (scan_cnt == 0) begin 
                digit_sel <= digit_sel + 1;
            end
        end
    end

    // [수정 2] 순서 뒤집기 로직 제거 (직관적으로 매핑)
    reg [3:0] cur_val;
    always @(*) begin
        cur_val = hex_digit[digit_sel]; 
    end

    // 7-Segment 디코딩 (0~9, A~F)
    reg [6:0] seg7;
    always @(*) begin
        case(cur_val)
            4'h0: seg7 = 7'b1111110;
            4'h1: seg7 = 7'b0110000;
            4'h2: seg7 = 7'b1101101;
            4'h3: seg7 = 7'b1111001;
            4'h4: seg7 = 7'b0110011;
            4'h5: seg7 = 7'b1011011;
            4'h6: seg7 = 7'b1011111;
            4'h7: seg7 = 7'b1110000;
            4'h8: seg7 = 7'b1111111;
            4'h9: seg7 = 7'b1111011;
            4'hA: seg7 = 7'b1110111; // A (필요시 사용)
            4'hB: seg7 = 7'b0011111; // b
            4'hC: seg7 = 7'b1001110; // C
            4'hD: seg7 = 7'b0111101; // d
            4'hE: seg7 = 7'b1001111; // E
            4'hF: seg7 = 7'b1000111; // F
            default: seg7 = 7'b0000000;
        endcase
    end

    // 출력 할당
    always @(*) begin
        // Digit Select (Active Low)
        // digit_sel 0 -> S0 (Rightmost)
        // digit_sel 7 -> S7 (Leftmost)
        AR_SEG_S0 = (digit_sel != 0);
        AR_SEG_S1 = (digit_sel != 1);
        AR_SEG_S2 = (digit_sel != 2);
        AR_SEG_S3 = (digit_sel != 3);
        AR_SEG_S4 = (digit_sel != 4);
        AR_SEG_S5 = (digit_sel != 5);
        AR_SEG_S6 = (digit_sel != 6);
        AR_SEG_S7 = (digit_sel != 7);

        AR_SEG_A = seg7[6];
        AR_SEG_B = seg7[5];
        AR_SEG_C = seg7[4];
        AR_SEG_D = seg7[3];
        AR_SEG_E = seg7[2];
        AR_SEG_F = seg7[1];
        AR_SEG_G = seg7[0];
        AR_SEG_DP = 1'b0;
    end
endmodule