module bank_core(
    input clk,
    input rst,

    // 버튼 입력 (1~12번)
    input btn1, btn2, btn3,
    input btn4, btn5, btn6,
    input btn7, btn8, btn9,
    input btn10, btn11, btn12,

    // DIP 스위치
    input [7:0] dip_sw,

    // 하드웨어 제어 출력
    output servo_pwm,
    output reg piezo_out,

    output reg led_p1, output reg led_p2,
    output reg led_r,  output reg led_g, output reg led_b,

    // Top으로 전달할 데이터
    output [31:0] current_cash, 
    output [31:0] current_acct, 
    output reg [31:0] seg_data_out, 
    
    output [2:0]  fail_count_out,
    output [2:0]  state_out,
    output [1:0]  mode_out,
    output reg    is_auth_out 
);
    // =========================================================
    // 1. 버튼 펄스 생성
    // =========================================================
    wire p1, p2, p3, p4, p5, p6, p7, p8, p9, p10, p11, p12;
    trigger T1  (.clk(clk), .btn(btn1),  .pulse(p1));
    trigger T2  (.clk(clk), .btn(btn2),  .pulse(p2));
    trigger T3  (.clk(clk), .btn(btn3),  .pulse(p3));
    trigger T4  (.clk(clk), .btn(btn4),  .pulse(p4));
    trigger T5  (.clk(clk), .btn(btn5),  .pulse(p5));
    trigger T6  (.clk(clk), .btn(btn6),  .pulse(p6));
    trigger T7  (.clk(clk), .btn(btn7),  .pulse(p7));
    trigger T8  (.clk(clk), .btn(btn8),  .pulse(p8));
    trigger T9  (.clk(clk), .btn(btn9),  .pulse(p9));
    trigger T10 (.clk(clk), .btn(btn10), .pulse(p10));
    trigger T11 (.clk(clk), .btn(btn11), .pulse(p11));
    trigger T12 (.clk(clk), .btn(btn12), .pulse(p12));

    // =========================================================
    // 2. 파라미터 및 변수
    // =========================================================
    localparam S_INIT_P1 = 3'd0;
    localparam S_INIT_P2 = 3'd1;
    localparam S_IDLE    = 3'd2;
    localparam S_LOCKED  = 3'd3;

    localparam MODE_DEPOSIT  = 2'd0;
    localparam MODE_WITHDRAW = 2'd1;
    localparam MODE_TRANSFER = 2'd2;
    localparam MODE_EARN     = 2'd3;

    reg [2:0] state;
    reg [1:0] cur_mode;
    reg cur_player;
    reg [31:0] cash_p1, acct_p1, cash_p2, acct_p2;
    reg [15:0] pwd_p1_set, pwd_p2_set, pwd_input;
    reg [2:0]  input_len;
    reg [2:0]  fail_cnt_p1, fail_cnt_p2;
    reg is_auth; 

    wire [31:0] amount = {24'd0, dip_sw}; 

    // Amount 표시용 BCD 변환
    reg [31:0] amount_bcd;
    always @(*) begin
        amount_bcd = 0;
        amount_bcd[3:0]   = amount % 10;
        amount_bcd[7:4]   = (amount / 10) % 10;
        amount_bcd[11:8]  = (amount / 100) % 10;
        amount_bcd[15:12] = (amount / 1000) % 10;
    end

    // =========================================================
    // 3. 서보 및 BGM 연결
    // =========================================================
    wire win_zone;
    wire servo_en = (state == S_IDLE) && (cur_mode == MODE_EARN);
    servo_controller SERVO (
        .clk(clk), 
        .rst(rst), 
        .en(servo_en),    
        .pwm_out(servo_pwm), 
        .win_zone(win_zone)
    );

    wire bgm_sound;
    bgm_player BGM_UNIT (
        .clk(clk), 
        .rst(rst), 
        .sound_out(bgm_sound)
    );

    // =========================================================
    // 4. Piezo Buzzer
    // =========================================================
    reg [23:0] buzz_timer;
    reg [1:0]  buzz_type;
    reg [15:0] b_div;

    reg buzz_start;
    reg [23:0] buzz_timer_next;
    reg [1:0]  buzz_type_next;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            buzz_timer <= 0;
            buzz_type <= 0;
            piezo_out <= 0;
            b_div <= 0;
        end else begin
            if (buzz_start) begin
                buzz_timer <= buzz_timer_next;
                buzz_type  <= buzz_type_next;
            end 
            else if (buzz_timer > 0) begin
                buzz_timer <= buzz_timer - 1;
                b_div <= b_div + 1;
                if (buzz_type == 1) piezo_out <= b_div[14]; 
                else if (buzz_type == 2) piezo_out <= b_div[15]; 
            end 
            else begin
                if ((state == S_IDLE) && (cur_mode == MODE_EARN)) begin
                    piezo_out <= bgm_sound;
                end else begin
                    piezo_out <= 0;
                end
                b_div <= 0;
            end
        end
    end

    // =========================================================
    // 5. 키 입력 및 7-Segment 데이터 설정
    // =========================================================
    reg [3:0] key_num;
    reg key_pressed;
    always @(*) begin
        key_pressed = 1;
        if      (p4) key_num = 4'd4;
        else if (p5) key_num = 4'd5;
        else if (p6) key_num = 4'd6;
        else if (p7) key_num = 4'd7;
        else if (p8) key_num = 4'd8;
        else if (p9) key_num = 4'd9;
        else key_pressed = 0;
    end

    always @(*) begin
        if (state == S_INIT_P1 || state == S_INIT_P2 || input_len > 0) begin
            seg_data_out = {pwd_input, 16'd0};
        end
        else if (state == S_LOCKED)
            seg_data_out = 32'd0;
        else
            seg_data_out = amount_bcd;
    end

    // =========================================================
    // 6. 메인 FSM
    // =========================================================
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= S_INIT_P1;
            cur_mode <= MODE_DEPOSIT; 
            cur_player <= 0;
            cash_p1 <= 100; acct_p1 <= 0;
            cash_p2 <= 100; acct_p2 <= 0;
            pwd_p1_set <= 0; pwd_p2_set <= 0;
            pwd_input <= 0; input_len <= 0;
            fail_cnt_p1 <= 5; fail_cnt_p2 <= 5;
            buzz_start <= 0;
            is_auth <= 0;
        end else begin
            buzz_start <= 0;
            if (p1) begin
                state <= S_INIT_P1;
                pwd_input <= 0; input_len <= 0;
                fail_cnt_p1 <= 5; fail_cnt_p2 <= 5;
                cash_p1 <= 100; acct_p1 <= 0;
                cash_p2 <= 100; acct_p2 <= 0;
                is_auth <= 0;
            end

            is_auth_out <= is_auth;

            // -------------------------------------------------------------
            // [비밀번호 입력 로직]
            // -------------------------------------------------------------
            if ((state == S_INIT_P1) || (state == S_INIT_P2) ||
                ((state == S_IDLE) && (cur_mode == MODE_WITHDRAW || cur_mode == MODE_TRANSFER) && !is_auth)) begin
                
                // 1. 숫자 입력
                if (key_pressed && input_len < 4) begin
                    pwd_input <= (pwd_input << 4) | key_num;
                    input_len <= input_len + 1;
                end
                
                // 2. [수정됨] BTN11: 백스페이스 기능
                if (p11 && input_len > 0) begin
                    pwd_input <= pwd_input >> 4; // 4567 -> 0456
                    input_len <= input_len - 1;
                end
            end

            // FSM 동작
            case (state)
                S_INIT_P1: 
                    if (p12 && input_len == 4) begin
                        pwd_p1_set <= pwd_input;
                        pwd_input <= 0; input_len <= 0;
                        state <= S_INIT_P2;
                    end

                S_INIT_P2:
                    if (p12 && input_len == 4) begin
                        pwd_p2_set <= pwd_input;
                        pwd_input <= 0; input_len <= 0;
                        state <= S_IDLE;
                    end

                S_IDLE: begin
                    if (p2) begin 
                        cur_player <= ~cur_player;
                        pwd_input <= 0; input_len <= 0;
                        is_auth <= 0; 
                    end
                    else if (p3) begin 
                        cur_mode <= cur_mode + 1;
                        pwd_input <= 0; input_len <= 0;
                        is_auth <= 0; 
                    end
                    // 플레이어의 실패 횟수가 0이면 잠김 상태로 이동
                    else if ((!cur_player && fail_cnt_p1==0) || (cur_player && fail_cnt_p2==0))
                        state <= S_LOCKED;
                    else begin
                        // EARN
                        if (cur_mode == MODE_EARN && p10) begin
                             buzz_start <= 1;
                             if (win_zone) begin
                                if (!cur_player) cash_p1 <= cash_p1 + 1;
                                else cash_p2 <= cash_p2 + 1;
                                buzz_type_next <= 1; buzz_timer_next <= 24'd2_500_000;
                             end else begin
                                buzz_type_next <= 2;
                                buzz_timer_next <= 24'd5_000_000;
                             end
                        end

                        // DEPOSIT
                        else if (cur_mode == MODE_DEPOSIT && p12) begin
                            if (!cur_player && cash_p1 >= amount) begin
                                cash_p1<=cash_p1-amount; acct_p1<=acct_p1+amount;
                                buzz_start<=1; buzz_type_next<=1; buzz_timer_next<=24'd5_000_000;
                            end else if (cur_player && cash_p2 >= amount) begin
                                cash_p2<=cash_p2-amount; acct_p2<=acct_p2+amount;
                                buzz_start<=1; buzz_type_next<=1; buzz_timer_next<=24'd5_000_000;
                            end else begin
                                buzz_start<=1;
                                buzz_type_next<=2; buzz_timer_next<=24'd50_000_000;
                            end
                        end

                        // WITHDRAW / TRANSFER
                        else if (cur_mode == MODE_WITHDRAW || cur_mode == MODE_TRANSFER) begin
                            if (!is_auth) begin
                                if (p12 && input_len == 4) begin
                                    if (pwd_input == (cur_player ? pwd_p2_set : pwd_p1_set)) begin
                                        is_auth <= 1;
                                        pwd_input <= 0; input_len <= 0;
                                        buzz_start<=1; buzz_type_next<=1; buzz_timer_next<=24'd2_500_000;
                                    end else begin
                                        if (!cur_player && fail_cnt_p1 > 0) fail_cnt_p1 <= fail_cnt_p1 - 1;
                                        else if (cur_player && fail_cnt_p2 > 0) fail_cnt_p2 <= fail_cnt_p2 - 1;
                                        buzz_start<=1; buzz_type_next<=2; buzz_timer_next<=24'd50_000_000;
                                        pwd_input <= 0;
                                        input_len <= 0;
                                    end
                                end
                            end
                            else if (is_auth && p12) begin
                                // -------------------------------------------------------------
                                // [수정됨] 성공 시 MODE_DEPOSIT(입금)으로 이동
                                // -------------------------------------------------------------
                                if (cur_mode == MODE_WITHDRAW) begin
                                    if (!cur_player && acct_p1 >= amount) begin
                                        acct_p1<=acct_p1-amount; cash_p1<=cash_p1+amount;
                                        buzz_start<=1; buzz_type_next<=1; buzz_timer_next<=24'd5_000_000;
                                        is_auth <= 0; 
                                        cur_mode <= MODE_DEPOSIT; // 성공 -> 입금 모드
                                    end else if (cur_player && acct_p2 >= amount) begin
                                        acct_p2<=acct_p2-amount; cash_p2<=cash_p2+amount;
                                        buzz_start<=1; buzz_type_next<=1; buzz_timer_next<=24'd5_000_000;
                                        is_auth <= 0;
                                        cur_mode <= MODE_DEPOSIT; // 성공 -> 입금 모드
                                    end else begin
                                        buzz_start<=1;
                                        buzz_type_next<=2; buzz_timer_next<=24'd50_000_000;
                                    end
                                end 
                                else begin // MODE_TRANSFER
                                    if (!cur_player && acct_p1 >= amount) begin
                                        acct_p1<=acct_p1-amount; acct_p2<=acct_p2+amount;
                                        buzz_start<=1; buzz_type_next<=1; buzz_timer_next<=24'd5_000_000;
                                        is_auth <= 0;
                                        cur_mode <= MODE_DEPOSIT; // 성공 -> 입금 모드
                                    end else if (cur_player && acct_p2 >= amount) begin
                                        acct_p2<=acct_p2-amount; acct_p1<=acct_p1+amount;
                                        buzz_start<=1; buzz_type_next<=1; buzz_timer_next<=24'd5_000_000;
                                        is_auth <= 0;
                                        cur_mode <= MODE_DEPOSIT; // 성공 -> 입금 모드
                                    end else begin
                                        buzz_start<=1;
                                        buzz_type_next<=2; buzz_timer_next<=24'd50_000_000;
                                    end
                                end
                            end
                        end
                    end
                end
                
                // -------------------------------------------------------------
                // [수정됨] 잠김 상태에서 플레이어 전환 가능하도록 변경
                // -------------------------------------------------------------
                S_LOCKED: begin
                    if (p2) begin
                        cur_player <= ~cur_player; // 플레이어 전환
                        pwd_input <= 0; input_len <= 0;
                        state <= S_IDLE; // IDLE로 보내서 재검사 (새 플레이어도 잠겼으면 다시 여기로 옴)
                    end
                end
            endcase
        end
    end

    // LED 출력
    always @(*) begin
        led_p1 = ~cur_player;
        led_p2 =  cur_player;
        case(cur_mode)
            MODE_DEPOSIT:   begin led_r=0; led_g=1; led_b=0; end
            MODE_WITHDRAW:  begin led_r=1; led_g=0; led_b=0; end
            MODE_TRANSFER:  begin led_r=0; led_g=0; led_b=1; end
            MODE_EARN:      begin led_r=1; led_g=1; led_b=0; end
            default:        begin led_r=0; led_g=0; led_b=0; end
        endcase
    end

    assign current_cash    = cur_player ? cash_p2 : cash_p1;
    assign current_acct    = cur_player ? acct_p2 : acct_p1;
    assign fail_count_out  = cur_player ? fail_cnt_p2 : fail_cnt_p1;
    assign state_out       = state;
    assign mode_out        = cur_mode;

endmodule