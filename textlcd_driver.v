module textlcd_driver(
    input clk,
    input rst,
    input [127:0] line1,
    input [127:0] line2,

    output reg [7:0] LCD_DATA,
    output reg LCD_RS,
    output reg LCD_RW,
    output reg LCD_E
);
    // 딜레이 로직 (그대로 유지)
    reg [5:0] state; 
    reg [19:0] delay_cnt;
    
    // State가 10 미만일 때(초기화 및 프레임 대기)는 16ms, 그 외(쓰기)는 50us
    wire [19:0] target_delay = (state >= 10) ? 20'd2_500 : 20'd800_000;
    wire dly = (delay_cnt >= target_delay);
    
    always @(posedge clk or posedge rst) begin
        if (rst) delay_cnt <= 0;
        else if (dly) delay_cnt <= 0;
        else delay_cnt <= delay_cnt + 1;
    end

    reg [7:0] e_cnt;
    localparam FSET  = 8'b00111000;
    localparam DISP  = 8'b00001100;
    localparam CLEAR = 8'b00000001;
    localparam ENTRY = 8'b00000110;

    reg [5:0] idx;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= 0;
            idx <= 0;
            LCD_E <= 0; LCD_RS <= 0; LCD_RW <= 0;
            LCD_DATA <= 0;
            e_cnt <= 0;
        end else begin
            case(state)
                0: if(dly) state <= 1;
                // Function Set
                1: begin 
                    LCD_RS<=0; LCD_DATA<=FSET; 
                    if(e_cnt < 50) begin LCD_E <= 1; e_cnt <= e_cnt + 1; end 
                    else begin LCD_E <= 0; e_cnt <= 0; state <= 2; end
                end
                2: if(dly) state <= 3;

                // Display On
                3: begin 
                    LCD_RS<=0; LCD_DATA<=DISP; 
                    if(e_cnt < 50) begin LCD_E <= 1; e_cnt <= e_cnt + 1; end 
                    else begin LCD_E <= 0; e_cnt <= 0; state <= 4; end
                end
                4: if(dly) state <= 5;
                
                // Clear Display (이 부분이 반복되면 깜빡임 발생)
                5: begin 
                    LCD_RS<=0; LCD_DATA<=CLEAR; 
                    if(e_cnt < 50) begin LCD_E <= 1; e_cnt <= e_cnt + 1; end 
                    else begin LCD_E <= 0; e_cnt <= 0; state <= 6; end
                end
                6: if(dly) state <= 7;
                
                // Entry Mode
                7: begin 
                    LCD_RS<=0; LCD_DATA<=ENTRY; 
                    if(e_cnt < 50) begin LCD_E <= 1; e_cnt <= e_cnt + 1; end 
                    else begin LCD_E <= 0; e_cnt <= 0; state <= 8; end
                end
                
                // [프레임 대기] 
                // state 8은 'dly' 조건(16ms)을 기다린 후 9로 넘어갑니다.
                // 반복 루프 시 여기로 돌아오면 화면을 지우지 않고 자연스럽게 갱신됩니다.
                8: if(dly) state <= 9;

                // Line 1 주소 설정
                9: begin 
                    LCD_RS<=0; LCD_DATA<=8'h80; 
                    if(e_cnt < 50) begin LCD_E <= 1; e_cnt <= e_cnt + 1; end 
                    else begin LCD_E <= 0; e_cnt <= 0; idx <= 0; state <= 10; end
                end

                // Line 1 쓰기
                10: begin
                    if(dly) begin 
                        if(idx < 16) begin
                            LCD_RS <= 1; LCD_DATA <= line1[127 - idx*8 -: 8];
                            state <= 20; 
                        end else begin
                            state <= 11; 
                        end
                    end
                end
                20: begin // 펄스
                    if(e_cnt < 50) begin LCD_E <= 1; e_cnt <= e_cnt + 1; end 
                    else begin LCD_E <= 0; e_cnt <= 0; idx <= idx + 1; state <= 10; end
                end

                // Line 2 주소 설정
                11: begin 
                    LCD_RS<=0; LCD_DATA<=8'hC0; 
                    if(e_cnt < 50) begin LCD_E <= 1; e_cnt <= e_cnt + 1; end 
                    else begin LCD_E <= 0; e_cnt <= 0; idx <= 0; state <= 12; end
                end

                // Line 2 쓰기
                12: begin
                    if(dly) begin
                        if(idx < 16) begin
                            LCD_RS <= 1; LCD_DATA <= line2[127 - idx*8 -: 8];
                            state <= 21; 
                        end else begin
                            // [핵심 수정] 
                            // state <= 0; // (X) 0으로 가면 화면을 지워서 깜빡임
                            state <= 8;    // (O) 8로 가서 16ms 대기 후 덮어쓰기 (깜빡임 없음)
                        end
                    end
                end
                21: begin // 펄스
                    if(e_cnt < 50) begin LCD_E <= 1; e_cnt <= e_cnt + 1; end 
                    else begin LCD_E <= 0; e_cnt <= 0; idx <= idx + 1; state <= 12; end
                end

            endcase
        end
    end
endmodule