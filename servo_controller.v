module servo_controller(
    input clk,      
    input rst,
    input en,       // [추가] 1일 때만 움직임, 0이면 멈춤
    output reg pwm_out, 
    output reg win_zone 
);
    localparam PERIOD = 1000000;
    localparam MIN_WIDTH = 25000;
    localparam MAX_WIDTH = 125000;

    reg [19:0] cnt;
    reg [19:0] duty;
    reg dir; 
    reg [15:0] speed_div;

    // 각도 계산 부분 (그대로 유지)
    wire [31:0] angle_calc = (duty - MIN_WIDTH) * 180;
    wire [31:0] angle_div  = (MAX_WIDTH - MIN_WIDTH);
    wire [7:0]  angle      = angle_calc / angle_div;

    always @(*) begin
        if (angle >= 60 && angle <= 100) win_zone = 1'b1;
        else win_zone = 1'b0;
    end

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            cnt <= 0;
            duty <= MIN_WIDTH;
            dir <= 0;
            pwm_out <= 0;
            speed_div <= 0;
        end else begin
            // 1. PWM 신호 생성 (이건 항상 돌아야 모터가 힘을 유지함)
            cnt <= cnt + 1;
            if (cnt >= PERIOD) cnt <= 0;

            if (cnt < duty) pwm_out <= 1;
            else pwm_out <= 0;

            // 2. 서보 모터 움직임 (여기만 수정!)
            speed_div <= speed_div + 1;
            if (speed_div == 20000) begin 
                speed_div <= 0;
                
                // [수정] en 신호가 1일 때만 각도(duty)를 변경
                if (en) begin 
                    if (dir == 0) begin 
                        if (duty < MAX_WIDTH) duty <= duty + 50;
                        else dir <= 1;
                    end else begin 
                        if (duty > MIN_WIDTH) duty <= duty - 50;
                        else dir <= 0;
                    end
                end
            end
        end
    end
endmodule