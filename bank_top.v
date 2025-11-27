module bank_top(
    input FPGA_CLK1,               // 50MHz Clock

    // 버튼 12개
    input [11:0] BTN,

    // DIP 스위치
    input [7:0] DIP_SW,

    // 하드웨어 출력
    output SERVO_OUT,
    output PIEZO,

    output LED_D1, LED_D2,
    output F_LED1_RED, F_LED1_GREEN, F_LED1_BLUE,

    // 7-Segment 출력
    output AR_SEG_A, AR_SEG_B, AR_SEG_C, AR_SEG_D,
    output AR_SEG_E, AR_SEG_F, AR_SEG_G, AR_SEG_DP,
    output AR_SEG_S0, AR_SEG_S1, AR_SEG_S2, AR_SEG_S3,
    output AR_SEG_S4, AR_SEG_S5, AR_SEG_S6, AR_SEG_S7,
    output SEG_A, SEG_B, SEG_C, SEG_D, SEG_E, SEG_F, SEG_G, SEG_DP,

    // Text LCD 출력
    output TLCD_RS, TLCD_RW, TLCD_E,
    output TLCD_D0, TLCD_D1, TLCD_D2, TLCD_D3,
    output TLCD_D4, TLCD_D5, TLCD_D6, TLCD_D7
);

    // =============================================================
    // 1. 버튼 매핑 (1~12번)
    // =============================================================
    wire [12:1] btns;
    assign btns = {
        BTN[11], BTN[10], BTN[9], BTN[8], BTN[7], BTN[6],
        BTN[5], BTN[4], BTN[3], BTN[2], BTN[1], BTN[0]
    };

    // =============================================================
    // 2. Bank Core 연결
    // =============================================================
    wire [31:0] cur_cash, cur_acct, seg_data;
    wire [2:0] fail_cnt;
    wire [2:0] core_state;
    wire [1:0] core_mode;
    wire is_auth; // [중요] 인증 상태 신호 (Core에서 받아옴)

    bank_core U_CORE(
        .clk(FPGA_CLK1),
        .rst(btns[1]),     // BTN1을 리셋으로 사용

        .btn1(btns[1]), .btn2(btns[2]), .btn3(btns[3]),
        .btn4(btns[4]), .btn5(btns[5]), .btn6(btns[6]),
        .btn7(btns[7]), .btn8(btns[8]), .btn9(btns[9]),
        .btn10(btns[10]), .btn11(btns[11]), .btn12(btns[12]),

        .dip_sw(DIP_SW),
        .servo_pwm(SERVO_OUT), .piezo_out(PIEZO),
       
        .led_p1(LED_D1), .led_p2(LED_D2),
        .led_r(F_LED1_RED), .led_g(F_LED1_GREEN), .led_b(F_LED1_BLUE),
        
        .current_cash(cur_cash), .current_acct(cur_acct),
        .seg_data_out(seg_data),
        .fail_count_out(fail_cnt),
        .state_out(core_state), .mode_out(core_mode),
        .is_auth_out(is_auth) // [추가됨] 인증 여부 연결
    );

    // =============================================================
    // 3. 7-Segment Display
    // =============================================================
    wire s0, s1, s2, s3, s4, s5, s6, s7_internal;

    sevenseg_p2 U7SEG(
        .clk(FPGA_CLK1), .rst(btns[1]),
        .value(seg_data),    
        .AR_SEG_A(AR_SEG_A), .AR_SEG_B(AR_SEG_B), .AR_SEG_C(AR_SEG_C),
        .AR_SEG_D(AR_SEG_D), .AR_SEG_E(AR_SEG_E), .AR_SEG_F(AR_SEG_F),
        .AR_SEG_G(AR_SEG_G), .AR_SEG_DP(AR_SEG_DP),
        .AR_SEG_S0(AR_SEG_S0), .AR_SEG_S1(AR_SEG_S1),
        .AR_SEG_S2(AR_SEG_S2), .AR_SEG_S3(AR_SEG_S3),
        .AR_SEG_S4(AR_SEG_S4), .AR_SEG_S5(AR_SEG_S5),
        .AR_SEG_S6(AR_SEG_S6), .AR_SEG_S7(AR_SEG_S7)
    );

    sevenseg_single SINGLE(
        .num(fail_cnt),
        .a(SEG_A), .b(SEG_B), .c(SEG_C), .d(SEG_D),
        .e(SEG_E), .f(SEG_F), .g(SEG_G), .dp(SEG_DP)
    );

    // =============================================================
    // 4. Text LCD 처리 (화면 전환 로직 포함)
    // =============================================================
    wire [63:0] str_cash, str_acct;
    number_to_ascii_8digit N1 (.num(cur_cash), .out(str_cash));
    number_to_ascii_8digit N2 (.num(cur_acct), .out(str_acct));

    reg [127:0] line1, line2;

    always @(*) begin
        case(core_state)
            // -----------------------------------------------------
            // 초기 비밀번호 설정 화면
            // -----------------------------------------------------
            3'd0: begin 
                line1 = "SET P1 PASSWORD "; 
                line2 = "HIT 4-9 THEN ENT"; 
            end
            3'd1: begin 
                line1 = "SET P2 PASSWORD "; 
                line2 = "HIT 4-9 THEN ENT"; 
            end

            // -----------------------------------------------------
            // 메인 동작 (IDLE) 화면
            // -----------------------------------------------------
            3'd2: begin 
                // [CASE A] 입금(0) 또는 돈 벌기(3) 모드
                // -> 인증 없이 항상 잔액을 보여줌
                if (core_mode == 0 || core_mode == 3) begin
                    line1 = { "C","A","S","H",":"," ", str_cash, " "," " }; // 16글자 맞춤
                    line2 = { "A","C","C","T",":"," ", str_acct, " "," " }; // 16글자 맞춤
                end 
                // [CASE B] 출금(1) 또는 이체(2) 모드
                // -> 인증 상태(is_auth)에 따라 화면 전환
                else begin
                    if (is_auth) begin
                        // 인증 성공 후: 잔액 및 거래 화면 표시
                        line1 = { "C","A","S","H",":"," ", str_cash, " "," " };
                        line2 = { "A","C","C","T",":"," ", str_acct, " "," " };
                    end else begin
                        // 인증 전: 비밀번호 입력 요구 화면
                        line1 = " ENTER PASSWORD ";
                        line2 = "                "; // 공백 줄
                    end
                end
            end

            // -----------------------------------------------------
            // 시스템 잠김 (Locked)
            // -----------------------------------------------------
            3'd3: begin 
                line1 = " SYSTEM LOCKED  "; 
                line2 = " CONTACT ADMIN  "; 
            end

            default: begin 
                line1 = "                "; 
                line2 = "                "; 
            end
        endcase
    end

    // LCD 드라이버 연결
    wire [7:0] lcd_bus;
    textlcd_driver LCD(
        .clk(FPGA_CLK1), .rst(btns[1]), 
        .line1(line1), .line2(line2),
        .LCD_DATA(lcd_bus), .LCD_RS(TLCD_RS), .LCD_RW(TLCD_RW), .LCD_E(TLCD_E)
    );
    assign {TLCD_D7, TLCD_D6, TLCD_D5, TLCD_D4, TLCD_D3, TLCD_D2, TLCD_D1, TLCD_D0} = lcd_bus;

endmodule