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
    // 1. 문자 출력 간격 (타이핑 속도)
    reg [19:0] delay_cnt;
    wire dly = (delay_cnt == 20'd800_000); // 약 16ms 마다 문자 출력
    
    always @(posedge clk or posedge rst) begin
        if (rst) delay_cnt <= 0;
        else if (dly) delay_cnt <= 0;
        else delay_cnt <= delay_cnt + 1;
    end

    // 2. LCD Enable 펄스 길이 확보용 카운터 (핵심 수정)
    // 50MHz 기준 50클럭 = 1us (LCD가 인식하기 충분한 시간)
    reg [7:0] e_cnt; 

    localparam FSET = 8'b00111000; // Function Set: 8-bit, 2-line, 5x7 dots
    localparam DISP = 8'b00001100; // Display On
    localparam CLEAR = 8'b00000001; // Clear Display
    localparam ENTRY = 8'b00000110; // Entry Mode

    reg [5:0] state;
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
                // 초기 대기
                0: if(dly) state <= 1;

                // [명령어 1] Function Set (2줄 모드 설정)
                1: begin 
                    LCD_RS<=0; LCD_DATA<=FSET; 
                    // Enable 신호를 1us 이상 유지하는 로직 추가
                    if(e_cnt < 50) begin 
                        LCD_E <= 1; 
                        e_cnt <= e_cnt + 1; 
                    end else begin 
                        LCD_E <= 0; 
                        e_cnt <= 0; 
                        state <= 2; 
                    end
                end
                2: if(dly) state <= 3; // 명령어 처리 대기

                // [명령어 2] Display On
                3: begin 
                    LCD_RS<=0; LCD_DATA<=DISP; 
                    if(e_cnt < 50) begin LCD_E <= 1; e_cnt <= e_cnt + 1; end 
                    else begin LCD_E <= 0; e_cnt <= 0; state <= 4; end
                end
                4: if(dly) state <= 5;

                // [명령어 3] Clear Display
                5: begin 
                    LCD_RS<=0; LCD_DATA<=CLEAR; 
                    if(e_cnt < 50) begin LCD_E <= 1; e_cnt <= e_cnt + 1; end 
                    else begin LCD_E <= 0; e_cnt <= 0; state <= 6; end
                end
                6: if(dly) state <= 7;

                // [명령어 4] Entry Mode
                7: begin 
                    LCD_RS<=0; LCD_DATA<=ENTRY; 
                    if(e_cnt < 50) begin LCD_E <= 1; e_cnt <= e_cnt + 1; end 
                    else begin LCD_E <= 0; e_cnt <= 0; state <= 8; end
                end
                8: if(dly) state <= 9;

                // ==========================================
                // Line 1 출력 준비 (주소 설정 0x80)
                // ==========================================
                9: begin 
                    LCD_RS<=0; LCD_DATA<=8'h80; 
                    if(e_cnt < 50) begin LCD_E <= 1; e_cnt <= e_cnt + 1; end 
                    else begin LCD_E <= 0; e_cnt <= 0; idx <= 0; state <= 10; end
                end

                // Line 1 데이터 쓰기 루프
                10: begin
                    if(dly) begin // 타이핑 속도에 맞춰 한 글자씩
                        if(idx < 16) begin
                            LCD_RS <= 1; // 데이터 모드
                            LCD_DATA <= line1[127 - idx*8 -: 8];
                            state <= 20; // 펄스 주는 상태로 이동
                        end else begin
                            state <= 11; // 다 썼으면 줄바꿈
                        end
                    end
                end

                // 데이터 쓰기용 Enable 펄스 발생 (Line 1)
                20: begin
                    if(e_cnt < 50) begin 
                        LCD_E <= 1; 
                        e_cnt <= e_cnt + 1; 
                    end else begin 
                        LCD_E <= 0; 
                        e_cnt <= 0; 
                        idx <= idx + 1; // 인덱스 증가
                        state <= 10;    // 다시 검사 단계로
                    end
                end

                // ==========================================
                // Line 2 출력 준비 (주소 설정 0xC0)
                // ==========================================
                11: begin 
                    LCD_RS<=0; LCD_DATA<=8'hC0; 
                    if(e_cnt < 50) begin LCD_E <= 1; e_cnt <= e_cnt + 1; end 
                    else begin LCD_E <= 0; e_cnt <= 0; idx <= 0; state <= 12; end
                end

                // Line 2 데이터 쓰기 루프
                12: begin
                    if(dly) begin
                        if(idx < 16) begin
                            LCD_RS <= 1;
                            LCD_DATA <= line2[127 - idx*8 -: 8];
                            state <= 21; // 펄스 주는 상태로 이동
                        end else begin
                            state <= 0; // 처음으로 복귀
                        end
                    end
                end

                // 데이터 쓰기용 Enable 펄스 발생 (Line 2)
                21: begin
                    if(e_cnt < 50) begin 
                        LCD_E <= 1; 
                        e_cnt <= e_cnt + 1; 
                    end else begin 
                        LCD_E <= 0; 
                        e_cnt <= 0; 
                        idx <= idx + 1;
                        state <= 12;
                    end
                end

            endcase
        end
    end
endmodule